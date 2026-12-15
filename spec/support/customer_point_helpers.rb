# frozen_string_literal: true

# 顧客ポイント系specの共通ヘルパー。
# 「残高 = ロットの残り合計」という不変条件の定義と、過去の付与を
# 再現するロット作成をここに一本化し、C2対象の各specで共用する。
module CustomerPointHelpers
  def build_customer(balance: 0, code: "CUS-PT-#{SecureRandom.hex(2).upcase}")
    Customer.create!(code: code, name: "ポイント顧客", point_balance: balance)
  end

  # 過去の付与を再現する: ロットを作り残高にも足す
  def grant(customer, points, expires_on:, source_kind: "earned")
    lot = customer.point_lots.create!(
      source_kind: source_kind, granted_points: points,
      remaining_points: points, expires_on: expires_on
    )
    customer.update!(point_balance: customer.point_balance + points)
    lot
  end

  def expect_balance_matches_lots(customer)
    customer.reload
    expect(customer.point_lots.sum(:remaining_points)).to eq(customer.point_balance)
  end
end
