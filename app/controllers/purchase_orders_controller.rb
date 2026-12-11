# frozen_string_literal: true

# 発注画面（一覧・詳細・登録・編集・削除・状態遷移・発注書PDF）。
# 入庫予定とは別管理で、金額・税額の計算と操作可否の判定はモデル側が持つ。
class PurchaseOrdersController < ApplicationController
  # wrap_parameters の include はモデル属性の代替になるため、フォームが送る
  # 全項目を列挙する。lines は PurchaseOrder のカラムではないので、
  # 含めないと params[:purchase_order] から明細が落ちてしまう
  wrap_parameters :purchase_order, include: [ :supplier_id, :warehouse_id,
                                             :order_date, :desired_delivery_date, :lines ]

  before_action :set_purchase_order, only: %i[show edit update destroy
                                              place_order complete cancel pdf]

  def index
    page_orders, pagination = paginate(filtered_orders.order(order_date: :desc, id: :desc))

    render inertia: "purchase_orders/index", props: {
      purchase_orders: page_orders.map { |order| serialize(order).with_lines },
      pagination: pagination,
      suppliers: Supplier.labeled_options,
      warehouses: Warehouse.labeled_options,
      statuses: PurchaseOrder.status_options,
      filters: filter_params
    }
  end

  def show
    render inertia: "purchase_orders/show", props: {
      purchase_order: serialize(@purchase_order).with_detail_lines
    }
  end

  def new
    today = Time.zone.today
    render inertia: "purchase_orders/new", props: {
      purchase_order: {
        supplier_id: "", warehouse_id: "",
        order_date: today.iso8601, desired_delivery_date: (today + 7).iso8601,
        lines: [ { product_id: "", quantity: 1, unit_price: 0, tax_rate: 10 } ]
      },
      **form_options
    }
  end

  def create
    purchase_order = PurchaseOrder.new(header_params)
    purchase_order.build_lines(line_params)
    if purchase_order.save
      redirect_to purchase_order_path(purchase_order)
    else
      redirect_with_errors(new_purchase_order_path, purchase_order)
    end
  end

  def edit
    return redirect_not_editable unless @purchase_order.editable?

    render inertia: "purchase_orders/edit", props: {
      purchase_order: serialize(@purchase_order).with_detail_lines,
      **form_options
    }
  end

  def update
    @purchase_order.update_with_lines(header_params, line_params)
    redirect_to purchase_order_path(@purchase_order)
  rescue ActiveRecord::RecordInvalid
    redirect_with_errors(edit_purchase_order_path(@purchase_order), @purchase_order)
  end

  def destroy
    destroy_and_redirect(@purchase_order, purchase_orders_path)
  end

  # 下書き→発注済
  def place_order
    transition { @purchase_order.place_order! }
  end

  # 発注済→完了
  def complete
    transition { @purchase_order.complete! }
  end

  # 下書き／発注済→キャンセル
  def cancel
    transition { @purchase_order.cancel! }
  end

  # 発注書PDF（仕入先宛）
  def pdf
    send_data PurchaseOrderPdf.new(@purchase_order).render,
              filename: "purchase_order_#{@purchase_order.order_number}.pdf",
              type: "application/pdf",
              disposition: "attachment"
  end

  private

  def set_purchase_order
    @purchase_order = PurchaseOrder.includes(:supplier, :warehouse,
                                             purchase_order_lines: :product).find(params[:id])
  end

  # 状態遷移の共通処理（可否判定とエラー文言はモデル側が持つ）
  def transition
    yield
    redirect_to purchase_order_path(@purchase_order)
  rescue ActiveRecord::RecordInvalid
    redirect_to purchase_order_path(@purchase_order),
                inertia: { errors: { base: @purchase_order.errors[:base].first } }
  end

  def header_params
    params.require(:purchase_order).permit(:supplier_id, :warehouse_id,
                                           :order_date, :desired_delivery_date)
  end

  # 明細パラメータ [{ product_id:, quantity:, unit_price:, tax_rate: }, ...]
  # （正規化は PurchaseOrder.normalize_lines）
  def line_params
    raw = params.require(:purchase_order)
                .permit(lines: [ :product_id, :quantity, :unit_price, :tax_rate ])[:lines] || []
    PurchaseOrder.normalize_lines(raw)
  end

  def form_options
    {
      suppliers: Supplier.labeled_options,
      warehouses: Warehouse.labeled_options,
      # 商品を選んだときの発注先自動補完用に、既定仕入先IDも一緒に渡す
      products: Product.ordered.includes(:default_supplier).map { |product|
        { id: product.id, label: product.label, default_supplier_id: product.default_supplier_id }
      },
      tax_rates: PurchaseOrder.tax_rate_options
    }
  end

  def filtered_orders
    PurchaseOrder.filtered(**filter_params)
  end

  def filter_params
    {
      order_number: params[:order_number] || "",
      supplier_id: params[:supplier_id] || "",
      warehouse_id: params[:warehouse_id] || "",
      status: params[:status] || "",
      ordered_from: params[:ordered_from] || "",
      ordered_to: params[:ordered_to] || ""
    }
  end

  def serialize(purchase_order)
    PurchaseOrderSerializer.new(purchase_order)
  end

  # 下書き以外の発注は編集画面を開けない（更新・削除のガードはモデル側）
  def redirect_not_editable
    redirect_to purchase_order_path(@purchase_order),
                inertia: { errors: { base: "下書き以外の発注は編集できません" } }
  end
end
