# frozen_string_literal: true

# 注文に一致する同梱設定を箱割り結果の先頭箱へ追加する。
class Shipping::PackingInsertAssigner
  def initialize(orders, first_box)
    @orders = orders
    @first_box = first_box
  end

  def call
    return if @first_box.nil?

    settings = PackingInsertSetting.includes(items: { product_registry: { product_variant: :product } })
                                   .to_a
    product_ids_by_order, plan_ids_by_order = catalog_ids_by_order

    @orders.each do |order|
      matching_settings = settings.select do |setting|
        setting.applies_to?(
          order,
          order_date: order.created_at.to_date,
          product_ids: product_ids_by_order.fetch(order.id, []),
          product_plan_ids: plan_ids_by_order.fetch(order.id, [])
        )
      end
      create_inserts(order, matching_settings)
    end
  end

  private

  def catalog_ids_by_order
    lines_by_order = OrderLine.joins(:product_variant)
                              .where(order_id: @orders.map(&:id))
                              .includes(product_variant: :product)
                              .group_by(&:order_id)
    product_ids = {}
    plan_ids = {}
    lines_by_order.each do |order_id, lines|
      product_ids[order_id] = lines.map { |line| line.product_variant.product_id }.uniq
      plan_ids[order_id] = lines.filter_map do |line|
        line.product_variant.product.product_plan_id
      end.uniq
    end
    [ product_ids, plan_ids ]
  end

  def create_inserts(order, settings)
    quantities = settings.flat_map(&:items)
                         .group_by(&:product_registry_id)
                         .transform_values { |items| items.sum(&:quantity) }
    quantities.each do |registry_id, quantity|
      @first_box.inserts.create!(
        order: order,
        product_registry_id: registry_id,
        quantity: quantity
      )
    end
  end
end
