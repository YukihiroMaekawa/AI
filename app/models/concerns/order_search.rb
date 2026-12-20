# frozen_string_literal: true

# 注文の検索・並び順・遅延判定の責務。一覧・CSVエクスポート・
# ダッシュボード・AIアシスタント照会はすべてここを通し、入口ごとに
# 絞り込み条件や遅延の定義が食い違わないようにする。
module OrderSearch
  extend ActiveSupport::Concern

  included do
    # 業務処理・一覧の優先順（配送予定日の早い順、同日は登録順）。
    # 一括引当・箱割り・欠品シミュレーションと各一覧で共用し、
    # 在庫が足りないときは配送予定日の早い注文から処理される
    scope :in_delivery_order, -> { order(:delivery_date, :id) }
  end

  class_methods do
    # 遅延アラート対象の注文（配送予定日の古い＝遅延の大きい順）
    def overdue(today = Time.zone.today)
      where(delivery_date: ...today)
        .where.not(status: Order::NON_OVERDUE_STATUSES)
        .order(:delivery_date, :order_number)
    end

    # 注文一覧の絞り込み（いずれも任意、部分一致は ILIKE）。
    # 絞り込みキーの正は Order::FILTER_KEYS（ListFilters が参照する）
    def filtered(order_number: nil, customer_id: nil, product_variant_id: nil,
                 recipient_name: nil, status: nil, delivery_from: nil, delivery_to: nil)
      scope = includes(:customer, :warehouse,
                       order_lines: { product_variant: [ :product, :product_registry ] })
      scope = scope.where(customer_id: customer_id) if customer_id.present?
      scope = scope.where("orders.order_number ILIKE ?", "%#{order_number}%") if order_number.present?
      if product_variant_id.present?
        scope = scope.joins(:order_lines).where(order_lines: { product_variant_id: product_variant_id }).distinct
      end
      scope = scope.where("orders.recipient_name ILIKE ?", "%#{recipient_name}%") if recipient_name.present?
      scope = scope.where(status: status) if status.present?
      scope = scope.where(delivery_date: delivery_from..) if delivery_from.present?
      scope = scope.where(delivery_date: ..delivery_to) if delivery_to.present?
      scope
    end
  end

  # 配送予定日を過ぎても未出荷か（出荷済・一部返品・全返品・キャンセルは
  # 遅延に含めない。配送予定日当日はまだ遅延ではない）
  def overdue?(today = Time.zone.today)
    delivery_date.present? && Order::NON_OVERDUE_STATUSES.exclude?(status) && delivery_date < today
  end

  # 遅延日数（配送予定日からの経過日数）
  def days_overdue(today = Time.zone.today)
    (today - delivery_date).to_i
  end
end
