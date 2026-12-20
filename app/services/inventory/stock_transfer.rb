# frozen_string_literal: true

# 在庫移動: ある棚の在庫（商品×棚×ロット）を別の棚へ移す。倉庫をまたぐ移動もできる。
#
# 移動できるのは引当可能数（在庫数 − 引当済み数 − 期限切れ数）まで。引当済み分は引当が
# その棚の在庫を参照しているため移動できない。
# ロット（賞味期限）は移動先でも引き継ぐ: 移動先の棚に同じ期限の在庫が
# あればそのロットへ合算し、無ければ同じ期限で新規作成する（ロット番号は
# 移動先のレコードに自動採番される）。
# 移動元の在庫が0になってもレコードは残す（在庫編集の流儀）。
# 全体を1つのトランザクションで囲み、在庫行は id 順にロックしてから
# 更新する（引当・出庫・入庫と同じ流儀）。SKU単位の集計（product_variant_stocks）は
# Stock のコールバックで、移動元・移動先の両倉庫分とも追随する。
class Inventory::StockTransfer
  class SameShelf < StandardError; end
  class InvalidQuantity < StandardError; end
  class ExceedsTransferable < StandardError; end
  class ExpectedTransferableChanged < StandardError; end
  class DestinationNotFound < StandardError; end

  def initialize(source_stock)
    @source_stock = source_stock
  end

  # 移動を実行し、移動先の在庫を返す。
  # destination_shelf: 移動先の棚、quantity: 移動数量（整数または整数文字列）
  # expected_transferable_quantity: 指定時は在庫行ロック後に移動可能数の一致を確認する
  def call(destination_shelf:, quantity:, expected_transferable_quantity: nil)
    raise DestinationNotFound, "移動先の棚が指定されていません" if destination_shelf.nil?
    if destination_shelf.id == @source_stock.shelf_id
      raise SameShelf, "移動元と移動先が同じ棚です（#{@source_stock.shelf.full_label}）"
    end
    qty = normalize_quantity!(quantity)

    Stock.transaction do
      destination = Stock.lot_for(product_variant_id: @source_stock.product_variant_id,
                                  shelf_id: destination_shelf.id,
                                  expiry_date: @source_stock.expiry_date)
      lock_stocks!(destination)
      ensure_expected_transferable!(expected_transferable_quantity)
      ensure_transferable!(qty)
      @source_stock.update!(quantity: @source_stock.quantity - qty)
      Inventory::StockMovementRecorder.call(
        stock: @source_stock, kind: "transfer_out", quantity_delta: -qty,
        reference_label: "移動先 #{destination_shelf.full_label}"
      )
      add_to_destination!(destination_shelf, qty)
    end
  end

  private

  # 移動数量の検証（1以上の整数のみ受け付ける）
  def normalize_quantity!(quantity)
    qty = begin
      Integer(quantity)
    rescue ArgumentError, TypeError
      nil
    end
    raise InvalidQuantity, "移動数量は1以上の整数で入力してください" if qty.nil? || qty < 1

    qty
  end

  # 移動元・移動先の在庫行を id 順にロックする（ロック時に最新値を読み直す）
  def lock_stocks!(destination)
    [ @source_stock, destination ].compact.sort_by(&:id).each(&:lock!)
  end

  # 移動可能数（在庫数 − 引当済み数 − 期限切れ数、0未満は0）を超えていないか確認する
  def ensure_transferable!(quantity)
    transferable = @source_stock.allocatable_quantity
    return if quantity <= transferable

    raise ExceedsTransferable,
          "移動可能数は#{transferable}個までです" \
          "（#{@source_stock.product_variant.sku_label} / #{@source_stock.shelf.full_label}: " \
          "在庫数#{@source_stock.quantity} − 引当済み数#{@source_stock.allocated_quantity}" \
          " − 期限切れ数#{@source_stock.expired_quantity}）"
  end

  def ensure_expected_transferable!(quantity)
    return if quantity.nil? || @source_stock.allocatable_quantity == quantity

    raise ExpectedTransferableChanged, "移動可能数が変更されています。提案を確認し直してください"
  end

  # 移動先の在庫へ加算する。在庫レコードが無ければ作る
  # （移動先行のロックは lock_stocks! で取得済み）
  def add_to_destination!(shelf, quantity)
    Stock.add_to_lot!(product_variant_id: @source_stock.product_variant_id, shelf_id: shelf.id,
                      expiry_date: @source_stock.expiry_date, quantity: quantity,
                      movement_kind: "transfer_in",
                      reference_label: "移動元 #{@source_stock.shelf.full_label}")
  end
end
