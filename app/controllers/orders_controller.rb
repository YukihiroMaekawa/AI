# frozen_string_literal: true

require "base64"

class OrdersController < ApplicationController
  # フォーム項目の正。wrap_parameters の include と permit で共用する。
  # wrap_parameters の include はモデル属性の代替になるため、フォームが送る
  # 全項目を列挙する。lines は Order のカラムではないので、含めないと
  # params[:order] から明細が落ちてしまう
  HEADER_FIELDS = %i[order_number customer_id used_points recipient_name
                     recipient_address recipient_phone recipient_latitude recipient_longitude
                     delivery_date delivery_time_slot
                     carrier payment_method].freeze
  LINE_FIELDS = %i[product_variant_id quantity].freeze

  wrap_parameters :order, include: [ *HEADER_FIELDS, :lines ]

  def index
    page_orders, pagination = paginate(
      filtered_orders.includes(
        :order_payment,
        order_lines: [ :ticket_issuances, { product_variant: { product: :product_plan } } ]
      ).order(:delivery_date, :order_number)
    )
    areas = Area.includes(:area_components).to_a

    render inertia: "orders/index", props: {
      orders: page_orders.map { |order|
        serialize(order).merge(
          ticket_issuances_count: order.order_lines.sum { |line| line.ticket_issuances.size },
          ticket_issuance_status_label: order.ticket_issuance_status_label,
          delivery_area_labels: Areas::AddressMatcher.call(
            address: order.recipient_address, areas: areas
          ).map(&:name)
        )
      },
      pagination: pagination,
      product_variants: ProductVariant.sales_options,
      customers: Customer.labeled_options,
      statuses: Order.status_options,
      filters: filter_params_for(Order),
      # カード登録の利用可否（STRIPE_SECRET_KEY 未設定なら無効表示）
      card_payment_enabled: Payments::StripeClient.enabled?
    }
  end

  def new
    render inertia: "orders/new", props: {
      order: {
        order_number: "", customer_id: "", used_points: 0, recipient_name: "",
        recipient_address: "", recipient_phone: "", recipient_latitude: "", recipient_longitude: "",
        delivery_date: "", status_label: Order::STATUSES["pending"],
        delivery_time_slot: "", carrier: Order::DEFAULT_CARRIER, payment_method: "",
        lines: [ { product_variant_id: "", quantity: 1 } ]
      },
      **form_props
    }
  end

  def create
    order = Order.new(header_params)
    order.build_lines(line_params)
    return redirect_with_errors(new_order_path, order) unless order.save

    # クレジットカードの注文は登録直後にカード登録（1円与信）へ進む
    redirect_after_save(order)
  end

  def edit
    order = Order.find(params[:id])
    serialized = serialize(order)
    lines = order.order_lines.map { |line| { product_variant_id: line.product_variant_id, quantity: line.quantity } }
    render inertia: "orders/edit", props: {
      order: serialized.merge(
        carrier: order.carrier || Order::DEFAULT_CARRIER,
        payment_method: order.payment_method,
        lines: lines
      ),
      arrival_window_label: order.arrival_window_label,
      **form_props,
      editable: order.editable?,
      # ポイント表示の初期値（残高・期限・利用可能上限・付与見込み）。
      # 入力変更後は point_preview へ問い合わせて更新する
      point_preview: Orders::PointPreview.call(
        customer: order.customer,
        lines: lines,
        used_points: order.used_points, order: order
      ),
      # 金額表示用（明細の単価スナップショットと税込合計。計算はサーバー側）
      amounts: serialized.slice(:lines, :subtotal, :tax_breakdown, :tax_total, :discount_total,
                   :point_discount_amount, :total_amount),
      # クレカのやり取り履歴と入金データ（入金済みのみ）
      card_payment_histories: order.card_payment_histories.recent_first.map { |history|
        { id: history.id, kind_label: history.kind_label,
          status_label: history.status_label, amount: history.amount,
          message: history.message,
          created_at: history.created_at.in_time_zone.strftime("%Y-%m-%d %H:%M") }
      },
      order_payment: order.order_payment && {
        payment_method_label: order.order_payment.payment_method_label,
        amount: order.order_payment.amount,
        received_at: order.order_payment.received_at.in_time_zone.strftime("%Y-%m-%d %H:%M")
      }
    }
  end

  def update
    order = Order.find(params[:id])
    order.update_with_lines(header_params.except(:order_number), line_params)
    # 支払い方法をクレジットカードへ変えた場合はカード登録へ進む
    redirect_after_save(order)
  rescue ActiveRecord::RecordInvalid
    redirect_with_errors(edit_order_path(order), order)
  end

  def destroy
    destroy_and_redirect(Order.find(params[:id]), orders_path)
  end

  def issue_tickets
    Orders::TicketIssuer.new(Order.find(params[:id])).call
    redirect_to orders_path, notice: "チケットを発券済みにしました"
  rescue Orders::TicketIssuer::InvalidStatus => e
    redirect_to orders_path, alert: e.message
  rescue Orders::TicketIssuer::NoSeatsAvailable => e
    redirect_to orders_path, alert: e.message
  end

  def ticket_issuances
    order = Order.includes(
      order_lines: [ { ticket_issuances: :seat }, { product_variant: :product } ]
    ).find(params[:id])
    return redirect_to orders_path unless order.tickets_issued?

    render inertia: "orders/ticket_issuances",
           props: { order_number: order.order_number,
                    ticket_issuances: ticket_issuance_props(order) }
  end

  private

  # 保存後の遷移。カード未登録のクレジットカード注文は、キー設定済みの
  # 場合だけ Stripe Checkout（setup）へ進み、それ以外は一覧へ戻る
  def redirect_after_save(order)
    unless order.card_registration_required? && Payments::StripeClient.enabled?
      return redirect_to orders_path
    end

    result = Payments::CardRegistrationCheckout.call(
      order: order,
      success_url: complete_order_card_payment_url(
        order, session_id: "{CHECKOUT_SESSION_ID}"
      ),
      cancel_url: orders_url
    )
    unless result.success?
      return redirect_to orders_path,
                         alert: "注文を保存しましたが、カード登録を開始できませんでした（#{result.message}）"
    end

    inertia_location(result.checkout_url)
  end

  # 登録・編集フォーム共通の選択肢props（正は各マスター・Order の定数）
  def form_props
    {
      product_variants: ProductVariant.sales_options,
      customers: Customer.labeled_options,
      carriers: Order.carrier_options,
      payment_methods: Order.payment_method_options,
      delivery_time_slots: Order.delivery_time_slot_options
    }
  end

  def header_params
    # status は業務フローで遷移させるため受け付けない（直接変更で
    # 引当・箱・在庫の整合を壊さない）
    params.require(:order).permit(*HEADER_FIELDS)
  end

  # 明細パラメータ [{ product_variant_id:, quantity: }, ...]（正規化は Order.normalize_lines）
  def line_params
    raw = params.require(:order).permit(lines: LINE_FIELDS)[:lines] || []
    Order.normalize_lines(raw)
  end

  def filtered_orders
    Order.filtered(**filter_params_for(Order))
  end

  def serialize(order)
    OrderSerializer.new(order).with_lines
  end

  def ticket_issuance_props(order)
    order.order_lines.flat_map do |line|
      line.ticket_issuances.map do |issuance|
        {
          ticket_type: line.product_variant.ticket_type,
          issuance_method_label: ProductPlan::TICKET_ISSUANCE_METHODS[issuance.issuance_method],
          seat_label: issuance.seat&.label,
          ticket_code: issuance.ticket_code,
          qr_code_svg: qr_code_svg(issuance)
        }
      end
    end
  end

  def qr_code_svg(issuance)
    return unless issuance.issuance_method == "qr"

    Base64.strict_encode64(RQRCode::QRCode.new(issuance.ticket_code).as_svg(module_size: 4))
  end
end
