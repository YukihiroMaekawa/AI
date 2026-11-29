# frozen_string_literal: true

class OrdersController < ApplicationController
  PER_PAGE = 20

  def index
    orders = filtered_orders.order(:delivery_date, :order_number)
    total_count = orders.count
    page = [ params[:page].to_i, 1 ].max
    total_pages = [ (total_count / PER_PAGE.to_f).ceil, 1 ].max
    page_orders = orders.offset((page - 1) * PER_PAGE).limit(PER_PAGE)

    render inertia: {
      orders: page_orders.map { |order| serialize(order) },
      pagination: { page: page, total_pages: total_pages, total_count: total_count },
      products: Product.labeled_options,
      statuses: Order.status_options,
      filters: filter_params
    }
  end

  def new
    render inertia: {
      order: {
        order_number: "", recipient_name: "",
        recipient_address: "", recipient_phone: "", delivery_date: "", status: "pending",
        carrier: "yamato",
        lines: [ { product_id: "", quantity: 1 } ]
      },
      products: Product.labeled_options,
      statuses: Order.status_options,
      carriers: Order.carrier_options
    }
  end

  def create
    order = Order.new(header_params)
    build_lines(order, line_params)
    if order.save
      redirect_to orders_path
    else
      redirect_to new_order_path, inertia: { errors: order.errors.to_hash(true) }
    end
  end

  def edit
    order = Order.find(params[:id])
    render inertia: {
      order: serialize(order).merge(
        carrier: order.carrier || "yamato",
        lines: order.order_lines.map { |line| { product_id: line.product_id, quantity: line.quantity } }
      ),
      products: Product.labeled_options,
      statuses: Order.status_options,
      carriers: Order.carrier_options
    }
  end

  def update
    order = Order.find(params[:id])
    if order.status == "allocated"
      redirect_to edit_order_path(order),
                  inertia: { errors: { base: "引当済みの注文は変更できません。先に引当を取り消してください" } }
      return
    end

    Order.transaction do
      order.assign_attributes(header_params.except(:order_number))
      order.order_lines.destroy_all
      build_lines(order, line_params)
      order.save!
    end
    redirect_to orders_path
  rescue ActiveRecord::RecordInvalid
    redirect_to edit_order_path(order), inertia: { errors: order.errors.to_hash(true) }
  end

  def destroy
    Order.find(params[:id]).destroy!
    redirect_to orders_path
  end

  def import_form
    result = session.delete(:import_result)
    render inertia: "orders/import", props: { result: result }
  end

  def import_csv
    file = params[:file]
    if file.blank?
      redirect_to import_orders_path, inertia: { errors: { file: "CSVファイルを選択してください" } }
      return
    end

    content = file.read
    batch = BatchRun.create!(
      kind: "csv_import",
      total_count: [ content.lines.count - 1, 0 ].max,
      payload: content
    )
    CsvImportJob.perform_later(batch.id)
    redirect_to batch_run_path(batch), notice: "CSV取り込みをバッチで開始しました"
  end

  def template
    send_data OrderCsvImporter.template_csv, filename: "orders_template.csv", type: "text/csv"
  end

  private

  def header_params
    params.require(:order).permit(:order_number, :recipient_name,
                                  :recipient_address, :recipient_phone, :delivery_date, :status, :carrier)
  end

  # 明細パラメータ [{ product_id:, quantity: }, ...]（空行は除外、同じ商品は合算）
  def line_params
    raw = params.require(:order).permit(lines: [ :product_id, :quantity ])[:lines] || []
    merged = {}
    raw.each do |line|
      product_id = line[:product_id].to_i
      next if product_id <= 0
      merged[product_id] = (merged[product_id] || 0) + line[:quantity].to_i
    end
    merged.map { |product_id, quantity| { product_id: product_id, quantity: quantity } }
  end

  def build_lines(order, lines)
    lines.each { |line| order.order_lines.build(line) }
  end

  def filtered_orders
    Order.filtered(**filter_params)
  end

  def filter_params
    {
      order_number: params[:order_number] || "",
      product_id: params[:product_id] || "",
      recipient_name: params[:recipient_name] || "",
      status: params[:status] || "",
      delivery_from: params[:delivery_from] || "",
      delivery_to: params[:delivery_to] || ""
    }
  end

  def serialize(order)
    lines = order.order_lines
    {
      id: order.id,
      order_number: order.order_number,
      lines: lines.map { |line|
        { product_label: line.product.label, quantity: line.quantity }
      },
      product_label: order.product_summary_label,
      quantity: order.total_quantity,
      recipient_name: order.recipient_name,
      recipient_address: order.recipient_address,
      recipient_phone: order.recipient_phone || "",
      delivery_date: order.delivery_date&.iso8601,
      status: order.status,
      status_label: order.status_label
    }
  end
end
