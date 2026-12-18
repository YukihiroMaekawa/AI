# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の注文API。識別子は内部IDではなく注文番号。
    # 業務ガードは画面側と共通で、変更・削除（キャンセル）は
    # 未出荷（pending）の注文だけに許可する。
    class OrdersController < BaseController
      before_action -> { set_order_by_number(:order_number) }, only: %i[show update destroy]

      # POST /api/v1/orders
      def create
        lines, errors = OrderLinesResolver.call(lines_param_required)
        customer, customer_errors = resolve_master_by_code(Customer, order_params[:customer_code],
                                                           param_key: :customer_code, label: "顧客コード")
        errors += customer_errors
        return render_unprocessable(errors) if errors.any?

        order = Order.new(create_attributes(customer))
        order.build_lines(lines)
        if order.save
          render json: OrderSerializer.new(order).as_json, status: :created
        else
          render_unprocessable(model_errors(order))
        end
      end

      # GET /api/v1/orders/:order_number
      def show
        render json: OrderSerializer.new(@order).as_json
      end

      # PATCH /api/v1/orders/:order_number
      # 送られた項目だけを更新する。lines が送られた場合のみ明細を全差し替えする。
      # 注文番号は変更不可（URLの注文番号が正で、ボディの値は無視する）。
      def update
        return render_conflict(@order, "変更") unless @order.pending?

        if order_params.key?(:customer_code)
          customer, customer_errors = resolve_master_by_code(
            Customer, order_params[:customer_code], param_key: :customer_code, label: "顧客コード"
          )
          return render_unprocessable(customer_errors) if customer_errors.any?

          @resolved_customer = customer
        end

        if order_params.key?(:lines)
          lines, errors = OrderLinesResolver.call(order_params[:lines])
          return render_unprocessable(errors) if errors.any?

          begin
            @order.update_with_lines(update_attributes, lines)
          rescue ActiveRecord::RecordInvalid
            return render_unprocessable(model_errors(@order))
          end
        else
          begin
            # 明細なし更新も注文行ロックの中で最新値を再確認してから
            # 更新する（使用ポイント差分の二重精算防止。Order#update_header）
            return render_conflict(@order, "変更") unless @order.update_header(update_attributes)
          rescue ActiveRecord::RecordInvalid
            return render_unprocessable(model_errors(@order))
          end
        end
        render json: OrderSerializer.new(@order.reload).as_json
      end

      # DELETE /api/v1/orders/:order_number
      # 物理削除はせず、ステータスを cancelled にする論理削除。
      # 既に cancelled の注文への再削除は 409（冪等にはしない）。
      def destroy
        if @order.cancelled?
          return render_conflict_errors([ "注文 #{@order.order_number} は既にキャンセル済みです" ])
        end
        return render_conflict(@order, "キャンセル") unless @order.pending?
        # ロック後の再確認で弾かれた場合（同時引当など）も競合として返す
        return render_conflict(@order, "キャンセル") unless @order.cancel!

        render json: OrderSerializer.new(@order).as_json
      end

      private

      def order_params
        params.permit(:order_number, :customer_code, :used_points, :recipient_name,
                      :recipient_address, :recipient_phone, :carrier, :payment_method, :delivery_date,
                      lines: [ :sales_code, :quantity ])
      end

      def create_attributes(customer)
        attrs = order_params.except(:lines, :customer_code).to_h.symbolize_keys
        attrs[:customer] = customer
        attrs[:used_points] = 0 if attrs[:used_points].nil?
        attrs[:carrier] = Order::DEFAULT_CARRIER if attrs[:carrier].blank?
        attrs[:payment_method] = nil if attrs[:payment_method].blank?
        attrs
      end

      def update_attributes
        attrs = order_params.except(:order_number, :customer_code, :lines).to_h.symbolize_keys
        attrs[:customer] = @resolved_customer if @resolved_customer
        attrs[:carrier] = Order::DEFAULT_CARRIER if attrs.key?(:carrier) && attrs[:carrier].blank?
        attrs[:payment_method] = nil if attrs.key?(:payment_method) && attrs[:payment_method].blank?
        attrs
      end

      def lines_param_required
        order_params[:lines] || []
      end

      def render_conflict(order, action)
        reason =
          case order.status
          when "allocated", "packed"
            "引当済みの注文は#{action}できません。先に引当を取り消してください"
          when "partially_shipped"
            "一部出荷済みの注文は#{action}できません"
          when "shipped"
            "出荷済みの注文は#{action}できません"
          when "partially_returned", "fully_returned"
            "返品済みの注文は#{action}できません"
          when "cancelled"
            "キャンセル済みの注文は#{action}できません"
          end
        render_conflict_errors([ reason ])
      end
    end
  end
end
