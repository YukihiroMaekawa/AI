# frozen_string_literal: true

# 顧客マスター画面用の表示整形。ポイント履歴は詳細画面用に分ける。
class CustomerSerializer
  def initialize(customer)
    @customer = customer
  end

  def base
    {
      id: @customer.id,
      code: @customer.code,
      name: @customer.name,
      address: @customer.address || "",
      phone: @customer.phone || "",
      email: @customer.email || "",
      point_balance: @customer.point_balance,
      orders_count: @customer.orders.size
    }
  end

  def with_point_transactions(transactions)
    base.merge(
      point_transactions: transactions.map { |transaction| serialize_transaction(transaction) }
    )
  end

  private

  def serialize_transaction(transaction)
    {
      id: transaction.id,
      kind: transaction.kind,
      kind_label: transaction.kind_label,
      points: transaction.points,
      balance_after: transaction.balance_after,
      order_number: transaction.order_number,
      created_at: transaction.created_at.iso8601
    }
  end
end
