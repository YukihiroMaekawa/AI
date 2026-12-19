# frozen_string_literal: true

# 棚卸し明細1行。開始時点の在庫（SKU・棚・ロット・帳簿数・引当済み数）を
# スナップショットとして持ち、実数（counted_quantity）を後から入力する。
# 差異は実数−帳簿数で、確定時にこの差異を現在の在庫数へ反映する
# （棚卸し中に起きた入出庫を消さないため、実数で上書きはしない）。
class StocktakingLine < ApplicationRecord
  include AuditLoggable

  belongs_to :stocktaking
  belongs_to :stock, optional: true
  belongs_to :product_variant, optional: true
  belongs_to :shelf, optional: true

  validates :sku, :product_label, :shelf_label, presence: true
  validates :book_quantity, :allocated_quantity, presence: true,
                                                 numericality: { only_integer: true,
                                                                 greater_than_or_equal_to: 0 }
  validates :counted_quantity, numericality: { only_integer: true,
                                               greater_than_or_equal_to: 0 },
                               allow_nil: true

  def counted?
    !counted_quantity.nil?
  end

  # 差異（実数−帳簿数）。未入力は nil
  def difference
    return nil unless counted?

    counted_quantity - book_quantity
  end

  # 差異の表示（正の値は + を付ける。未入力は「未入力」）
  def difference_label
    return "未入力" unless counted?
    return "+#{difference}" if difference.positive?

    difference.to_s
  end
end
