# frozen_string_literal: true

# 返品の在庫戻し。返品登録済みの箱について、箱の全量を元の棚・元のロットへ戻す。
#
# ルール:
# - 戻し先は箱明細（shipment_box_items）に記録した引当元の棚・賞味期限。
#   商品は引当の注文明細から引く。同じロット（商品 × 棚 × 賞味期限）の
#   明細は合算して1回で戻す
# - 元の在庫行が無ければ、同じ棚・同じ賞味期限で再作成する
#   （ロット番号は Stock の自動採番に任せる）
# - 増やすのは在庫数（quantity）のみ。引当済み数は変えない
# - 賞味期限切れのロットへ戻した分は期限切れ数へ即時反映し、
#   引当対象から外れるようにする（日次ワーカーの再計算を待たない）
# - 戻しは1回まで。戻した後は返品取消も戻しの取消もできない
#   （取消ガードは ShipmentReturn モデル側）
#
# 全体を1つのトランザクションで囲み、返品レコードと在庫行はロックしてから
# 更新する（引当・出庫・入庫と同じ流儀）。商品単位の集計（product_stocks）は
# Stock のコールバックで追随する。
class ReturnRestocker
  class Error < StandardError; end
  class AlreadyRestocked < Error; end
  class EmptyBox < Error; end

  def initialize(shipment_return)
    @shipment_return = shipment_return
  end

  # 在庫戻しを実行し、返品レコードを返す
  def restock!
    ShipmentReturn.transaction do
      @shipment_return.lock!
      if @shipment_return.restocked?
        raise AlreadyRestocked, "この返品は在庫戻し済みです"
      end

      groups = restock_groups
      raise EmptyBox, "箱の中身が無いため在庫へ戻せません" if groups.empty?

      stocks = resolve_stocks(groups)
      lock_stocks!(stocks)
      groups.each do |key, quantity|
        add_to_stock!(key, quantity, stocks[key])
      end
      @shipment_return.update!(restocked_at: Time.current)
    end
    @shipment_return
  end

  private

  # 箱の中身をロット（商品 × 元の棚 × 賞味期限）ごとに合算する。
  # 戻り値は { [product_id, shelf_id, expiry_date] => 数量 }
  def restock_groups
    items = @shipment_return.shipment_box.items.includes(allocation: :order_line)
    items.each_with_object(Hash.new(0)) do |item, groups|
      key = [ item.allocation.order_line.product_id, item.source_shelf_id,
              item.source_expiry_date ]
      groups[key] += item.quantity
    end
  end

  # ロットごとの既存在庫行を引く（無いロットは nil。後で再作成する）
  def resolve_stocks(groups)
    groups.keys.to_h do |product_id, shelf_id, expiry_date|
      stock = Stock.lot_for(product_id: product_id, shelf_id: shelf_id,
                            expiry_date: expiry_date)
      [ [ product_id, shelf_id, expiry_date ], stock ]
    end
  end

  # 既存の在庫行を id 順にロックする（ロック時に最新値を読み直す）
  def lock_stocks!(stocks)
    stocks.values.compact.sort_by(&:id).each(&:lock!)
  end

  # ロットの在庫へ数量を加算する。在庫行が無ければ再作成する。
  # 期限切れ数は戻し後の在庫数に合わせて即時再計算する
  def add_to_stock!(key, quantity, stock)
    product_id, shelf_id, expiry_date = key
    if stock
      new_quantity = stock.quantity + quantity
      # 廃棄で在庫数が引当済み数を下回っているロットへ戻す場合も、
      # 戻し自体は止めない（在庫数は増える方向のため）
      stock.allow_quantity_below_allocated = true
      stock.update!(quantity: new_quantity,
                    expired_quantity: expired_quantity_for(expiry_date, new_quantity))
    else
      Stock.create!(product_id: product_id, shelf_id: shelf_id, expiry_date: expiry_date,
                    quantity: quantity,
                    expired_quantity: expired_quantity_for(expiry_date, quantity))
    end
  end

  # 賞味期限を過ぎたロットは残数全量が期限切れ数（ExpiredStockRefresher と同じ定義）
  def expired_quantity_for(expiry_date, quantity)
    expiry_date.present? && expiry_date < Date.current ? quantity : 0
  end
end
