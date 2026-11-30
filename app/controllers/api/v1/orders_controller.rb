# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の注文API。識別子は内部IDではなく注文番号。
    # 業務ガードは画面側と共通で、変更・削除（キャンセル）は
    # 未出荷（pending）の注文だけに許可する。
    class OrdersController < BaseController
      before_action :set_order, only: %i[show update destroy]

      # POST /api/v1/orders
      def create
        lines, errors = resolve_lines(lines_param_required)
        return render_unprocessable(errors) if errors.any?

        order = Order.new(create_attributes)
        order.build_lines(lines)
        if order.save
          render json: order_json(order), status: :created
        else
          render_unprocessable(model_errors(order))
        end
      end

      # GET /api/v1/orders/:order_number
      def show
        render json: order_json(@order)
      end

      # PATCH /api/v1/orders/:order_number
      # 送られた項目だけを更新する。lines が送られた場合のみ明細を全差し替えする。
      # 注文番号は変更不可（URLの注文番号が正で、ボディの値は無視する）。
      def update
        return render_conflict(@order, "変更") unless @order.pending?

        if order_params.key?(:lines)
          lines, errors = resolve_lines(order_params[:lines])
          return render_unprocessable(errors) if errors.any?

          begin
            @order.update_with_lines(update_attributes, lines)
          rescue ActiveRecord::RecordInvalid
            return render_unprocessable(model_errors(@order))
          end
        elsif !@order.update(update_attributes)
          return render_unprocessable(model_errors(@order))
        end
        render json: order_json(@order.reload)
      end

      # DELETE /api/v1/orders/:order_number
      # 物理削除はせず、ステータスを cancelled にする論理削除。
      # 既に cancelled の注文への再削除は 409（冪等にはしない）。
      def destroy
        if @order.cancelled?
          return render json: { errors: [ "注文 #{@order.order_number} は既にキャンセル済みです" ] },
                        status: :conflict
        end
        return render_conflict(@order, "キャンセル") unless @order.pending?

        @order.update!(status: "cancelled")
        render json: order_json(@order)
      end

      private

      def set_order
        @order = Order.includes(order_lines: :product)
                      .find_by(order_number: params[:order_number])
        return if @order

        render json: { errors: [ "注文番号 #{params[:order_number]} の注文が見つかりません" ] },
               status: :not_found
      end

      def order_params
        params.permit(:order_number, :recipient_name, :recipient_address,
                      :recipient_phone, :carrier, :delivery_date,
                      lines: [ :product_code, :quantity ])
      end

      def create_attributes
        attrs = order_params.except(:lines).to_h.symbolize_keys
        attrs[:carrier] = "yamato" if attrs[:carrier].blank?
        attrs
      end

      def update_attributes
        attrs = order_params.except(:order_number, :lines).to_h.symbolize_keys
        attrs[:carrier] = "yamato" if attrs.key?(:carrier) && attrs[:carrier].blank?
        attrs
      end

      def lines_param_required
        order_params[:lines] || []
      end

      # 明細の product_code を商品マスターで解決する。
      # 戻り値は [解決済み明細 [{ product_id:, quantity: }], エラー文字列の配列]。
      # 同じ商品コードが複数行ある場合は画面・CSVと同じく合算する。
      # 数量の検証もここで行い、エラーは行番号で特定できる形にする。
      def resolve_lines(raw_lines)
        errors = []
        merged = {}
        Array(raw_lines).each_with_index do |line, index|
          unless line.is_a?(ActionController::Parameters) || line.is_a?(Hash)
            errors << "lines[#{index}]: 形式が不正です"
            next
          end

          code = line[:product_code].to_s.strip
          product = code.present? && Product.find_by(code: code)
          unless product
            errors << "lines[#{index}].product_code: 商品コード「#{code}」が存在しません"
            next
          end

          quantity = begin
            Integer(line[:quantity])
          rescue ArgumentError, TypeError
            nil
          end
          if quantity.nil? || quantity <= 0
            errors << "lines[#{index}].quantity: は1以上の整数で入力してください"
            next
          end

          merged[product.id] = (merged[product.id] || 0) + quantity
        end
        lines = merged.map { |product_id, quantity| { product_id: product_id, quantity: quantity } }
        [ lines, errors ]
      end

      def order_json(order)
        {
          order_number: order.order_number,
          status: order.status,
          recipient_name: order.recipient_name,
          recipient_address: order.recipient_address,
          recipient_phone: order.recipient_phone,
          carrier: order.carrier.presence || "yamato",
          delivery_date: order.delivery_date&.iso8601,
          slip_number: order.slip_number,
          lines: order.order_lines.map do |line|
            { product_code: line.product.code, product_name: line.product.name,
              quantity: line.quantity }
          end
        }
      end

      def render_unprocessable(errors)
        render json: { errors: errors }, status: :unprocessable_entity
      end

      def render_conflict(order, action)
        reason =
          case order.status
          when "allocated", "packed"
            "引当済みの注文は#{action}できません。先に引当を取り消してください"
          when "shipped"
            "出荷済みの注文は#{action}できません"
          when "cancelled"
            "キャンセル済みの注文は#{action}できません"
          end
        render json: { errors: [ reason ] }, status: :conflict
      end

      # モデルの検証エラーを「項目: メッセージ」の形に整える（:base はそのまま）
      def model_errors(record)
        record.errors.map do |error|
          error.attribute == :base ? error.message : "#{error.attribute}: #{error.message}"
        end
      end
    end
  end
end
