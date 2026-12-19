# frozen_string_literal: true

# 棚卸しの取消。棚卸し中だけ取り消せる。在庫には触らない
# （確定前は在庫へ反映していないため、戻すものもない）。
class Inventory::Stocktaking::Cancel
  def self.call(stocktaking:)
    Stocktaking.transaction do
      stocktaking.lock!
      ensure_cancellable!(stocktaking)
      stocktaking.update!(status: :cancelled, cancelled_at: Time.current)
    end
    stocktaking
  end

  def self.ensure_cancellable!(stocktaking)
    return if stocktaking.counting?

    raise Inventory::Stocktaking::InvalidOperation,
          "棚卸し中の棚卸しだけ取り消せます"
  end
  private_class_method :ensure_cancellable!
end
