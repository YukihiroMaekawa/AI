# frozen_string_literal: true

# クーポン割引額の計算ルール（SSoT）。割引は税込合計に対して行い、
# 定額はその金額、定率は残額（先に適用したクーポンを引いた税込合計）に
# 率を掛けて1円未満を切り捨てる。割引額は残額を超えない（合計は0円まで）。
class Coupons::DiscountCalculator
  def self.amount(discount_type, discount_value, remaining_amount)
    return 0 if remaining_amount <= 0

    amount = if discount_type == "percentage"
               remaining_amount * discount_value.to_i / 100
    else
               discount_value.to_i
    end
    [ amount, remaining_amount ].min
  end
end
