# frozen_string_literal: true

# 顧客とポイントの要約（顧客数・残高合計・残高の多い顧客のランクと、
# 直近のポイント履歴。住所・電話・メールは含めない）
class AiAssistant::Tools::Customers < AiAssistant::Tools::Base
  def self.definition
    {
      name: "customers",
      description: "顧客マスターとポイント残高・顧客ランクの要約（顧客コード・名称での検索、" \
                   "残高の多い順の一覧、期限が近いポイントと直近のポイント付与・利用・返還・手動調整・失効履歴）",
      parameters: {
        type: "OBJECT",
        properties: {
          keyword: { type: "STRING", description: "顧客コードまたは顧客名の部分一致" }
        }
      }
    }
  end

  def call
    customers = Customer.left_joins(:orders).group(:id)
                        .select("customers.*, COUNT(orders.id) AS orders_count_value")
    keyword = args["keyword"].to_s.strip
    if keyword.present?
      pattern = "%#{escape_like(keyword)}%"
      customers = customers.where("code ILIKE :pattern OR name ILIKE :pattern",
                                  pattern: pattern)
    end

    listed = customers.reorder(point_balance: :desc, code: :asc).limit(LIMIT).to_a
    rank_infos = Customers::CustomerRank.infos_for(listed)
    @expiring_soon_by_customer = PointLot.expiring_soon
                                         .where(customer_id: listed.map(&:id))
                                         .group(:customer_id).sum(:remaining_points)
    @nearest_expiry_by_customer = PointLot.available
                                          .where(customer_id: listed.map(&:id))
                                          .group(:customer_id).minimum(:expires_on)
    {
      customer_count: Customer.count,
      total_point_balance: Customer.sum(:point_balance),
      customers: listed.map { |customer| summary(customer, rank_infos[customer.id]) },
      recent_point_transactions: PointTransaction.recent.includes(:customer).limit(LIMIT).map { |tx|
        transaction_summary(tx)
      }
    }
  end

  private

  def summary(customer, rank_info)
    {
      code: customer.code,
      name: customer.name,
      point_balance: customer.point_balance,
      point_revocation_debt: customer.point_revocation_debt,
      rank: rank_info[:rank],
      point_rate_percent: rank_info[:point_rate_percent],
      cumulative_purchase_amount: rank_info[:cumulative_purchase_amount],
      expiring_soon_points: @expiring_soon_by_customer[customer.id].to_i,
      nearest_point_expires_on: @nearest_expiry_by_customer[customer.id]&.iso8601,
      orders_count: customer.orders_count_value.to_i
    }
  end

  def transaction_summary(transaction)
    {
      customer_code: transaction.customer.code,
      order_number: transaction.order_number,
      kind_label: transaction.kind_label,
      points: transaction.points,
      balance_after: transaction.balance_after,
      created_at: transaction.created_at.iso8601
    }
  end
end
