# frozen_string_literal: true

# 在庫の廃棄。在庫画面から在庫（ロット）を直接減らし、廃棄履歴に残す。
#
# ルール:
# - 理由が「期限切れ」（DisposalReason#expired?、コードで判定）の場合は
#   期限切れ数までしか廃棄できない。
# - 他の理由（破損など）は在庫数の範囲で数を指定できる。
# - 引当済み分も廃棄できる。その場合は在庫数だけを減らし、引当
#   （引当済み数・引当レコード）は残す。在庫数が引当済み数を下回る
#   状態になり、そのまま出庫すると出庫登録で在庫不足エラーになる。
# - 期限切れ理由で廃棄したら期限切れ数も同数減らす。それ以外の理由でも、
#   廃棄後の在庫数を期限切れ数が上回らないよう丸める。
#
# 全体を1つのトランザクションで囲み、在庫行はロックしてから更新する
# （引当・出庫・入庫と同じ流儀）。SKU単位の集計（product_variant_stocks）は
# Stock のコールバックで追随する。
class Inventory::StockDisposer
  class ReasonRequired < StandardError; end
  class InvalidQuantity < StandardError; end
  class ExceedsDisposable < StandardError; end

  def initialize(stock)
    @stock = stock
  end

  # 廃棄を実行し、作られた廃棄履歴を返す。
  # reason: 廃棄理由（DisposalReason）、quantity: 廃棄数量（整数または整数文字列）
  def call(reason:, quantity:)
    raise ReasonRequired, "廃棄理由を選択してください" if reason.nil?

    qty = normalize_quantity!(quantity)

    Stock.transaction do
      @stock.lock!
      ensure_disposable!(reason, qty)
      apply_disposal!(reason, qty)
    end
  end

  private

  # 廃棄数量の検証（1以上の整数のみ受け付ける）
  def normalize_quantity!(quantity)
    qty = begin
      Integer(quantity)
    rescue ArgumentError, TypeError
      nil
    end
    raise InvalidQuantity, "廃棄数量は1以上の整数で入力してください" if qty.nil? || qty < 1

    qty
  end

  # 理由ごとの上限（期限切れは期限切れ数まで、それ以外は在庫数まで）を確認する
  def ensure_disposable!(reason, quantity)
    limit = reason.expired? ? @stock.expired_quantity : @stock.quantity
    return if quantity <= limit

    raise ExceedsDisposable, exceeds_message(reason, limit)
  end

  def exceeds_message(reason, limit)
    if reason.expired?
      return "期限切れの廃棄は期限切れ数（#{limit}個）までです" \
        "（#{@stock.product_variant.sku_label} / #{@stock.shelf.full_label} / ロット #{@stock.lot_number}）"
    end

    "廃棄数量は在庫数（#{limit}個）までです" \
      "（#{@stock.product_variant.sku_label} / #{@stock.shelf.full_label} / ロット #{@stock.lot_number}）"
  end

  # 在庫数を減らし（引当済み分への食い込みをこの経路だけ許可する）、
  # 期限切れ数を調整して、廃棄履歴を作る
  def apply_disposal!(reason, quantity)
    new_quantity = @stock.quantity - quantity
    new_expired = reason.expired? ? @stock.expired_quantity - quantity : @stock.expired_quantity
    new_expired = [ new_expired, new_quantity ].min

    @stock.allow_quantity_below_allocated = true
    @stock.update!(quantity: new_quantity, expired_quantity: new_expired)
    disposal = StockDisposal.create!(stock: @stock, disposal_reason: reason, quantity: quantity)
    Inventory::StockMovementRecorder.call(stock: @stock, kind: "disposal",
                                          quantity_delta: -quantity,
                                          reference_label: "廃棄理由 #{reason.name}")
    disposal
  end
end
