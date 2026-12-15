# frozen_string_literal: true

# 顧客マスター画面用の表示整形。詳細画面ではポイント履歴に加えて
# 注文履歴・問い合わせ履歴（いずれも直近分）をまとめて渡す。
class CustomerSerializer
  # 顧客詳細に表示する有効ロットの件数（期限の早い順）
  POINT_LOTS_LIMIT = 20

  # rank_info / orders_count は一覧表示でまとめて求めた値（省略時は1件ずつ求める）
  def initialize(customer, rank_info: nil, orders_count: nil)
    @customer = customer
    @rank_info = rank_info
    @orders_count = orders_count
  end

  def base
    rank_info = @rank_info || Customers::CustomerRank.info_for(@customer)
    {
      id: @customer.id,
      code: @customer.code,
      name: @customer.name,
      address: @customer.address || "",
      phone: @customer.phone || "",
      email: @customer.email || "",
      point_balance: @customer.point_balance,
      point_revocation_debt: @customer.point_revocation_debt,
      orders_count: @orders_count.nil? ? @customer.orders.count : @orders_count,
      rank: rank_info[:rank],
      rank_label: rank_info[:rank_label],
      point_rate_percent: rank_info[:point_rate_percent],
      cumulative_purchase_amount: rank_info[:cumulative_purchase_amount]
    }
  end

  # 顧客詳細用。履歴は直近分だけを渡し、全件数は別に添える
  def detail(point_transactions:, orders:, inquiries:)
    base.merge(
      point_lots: available_point_lots.map { |lot| serialize_point_lot(lot) },
      point_lots_total_count: @customer.point_lots.available.count,
      expiring_soon_points: @customer.expiring_soon_points,
      expiring_soon_days: PointLot::EXPIRING_SOON_DAYS,
      nearest_point_expires_on: @customer.nearest_point_expires_on&.iso8601,
      point_transactions: point_transactions.map { |tx| serialize_transaction(tx) },
      orders: orders.map { |order| serialize_order(order) },
      orders_total_count: @customer.orders.count,
      inquiries: inquiries.map { |inquiry| InquirySerializer.new(inquiry).with_messages },
      inquiries_total_count: @customer.inquiries.count
    )
  end

  private

  def available_point_lots
    @customer.point_lots.available.fefo.limit(POINT_LOTS_LIMIT)
  end

  # 期限が近いかどうかの判定はサーバー側（PointLot）が正
  def serialize_point_lot(lot)
    {
      id: lot.id,
      source_label: lot.source_label,
      granted_points: lot.granted_points,
      remaining_points: lot.remaining_points,
      expires_on: lot.expires_on.iso8601,
      expiring_soon: lot.expiring_soon?
    }
  end

  def serialize_transaction(transaction)
    {
      id: transaction.id,
      kind: transaction.kind,
      kind_label: transaction.kind_label,
      points: transaction.points,
      # 符号はサーバー側で決める（増える種別は正、減る種別は負）
      signed_points: transaction.signed_points,
      balance_after: transaction.balance_after,
      # 手動調整は注文に紐付かないため注文番号は null、代わりに理由を持つ
      order_number: transaction.order_number,
      reason: transaction.reason,
      created_at: transaction.created_at.iso8601
    }
  end

  # 注文履歴の1行分。金額（税込）・ステータスラベル等の判定は
  # OrderSerializer（サーバー側）の結果をそのまま使う
  def serialize_order(order)
    OrderSerializer.new(order).base.slice(
      :id, :order_number, :product_label, :quantity, :delivery_date,
      :status, :status_label, :total_amount, :used_points, :earned_points
    )
  end
end
