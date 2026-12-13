# frozen_string_literal: true

# ポイント失効バッチの本体。有効期限を過ぎたロットを持つ顧客ごとに、
# 顧客行をロックして失効させる（Customers::CustomerPoints::ExpireOverdue.call）。
# 顧客単位でトランザクションを分けるため、1顧客で失敗しても
# 他の顧客の失効は進む。何度実行しても二重失効しない（冪等）。
# PointExpiryJob から1日1回起動する。
class Customers::PointExpirer
  def self.call(today: Date.current)
    new(today: today).call
  end

  def initialize(today: Date.current)
    @today = today
  end

  # 失効した顧客数とポイント数の合計を返す（監査ログの詳細用）
  def call
    expired_customers = 0
    expired_points = 0

    customer_ids_with_overdue_lots.each do |customer_id|
      points = expire_customer!(customer_id)
      next if points <= 0

      expired_customers += 1
      expired_points += points
    end

    { customers: expired_customers, points: expired_points }
  end

  private

  def customer_ids_with_overdue_lots
    PointLot.overdue(@today).distinct.pluck(:customer_id)
  end

  # 利用・付与などの操作と競合しないよう、顧客行ロックから始める
  # （ロック順序は Customers::CustomerPoints の各操作と揃える）
  def expire_customer!(customer_id)
    points = 0
    Customer.transaction do
      customer = Customer.lock.find(customer_id)
      points = Customers::CustomerPoints::ExpireOverdue.call(customer, today: @today)
    end
    points
  end
end
