# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の在庫引当API。識別子は注文番号、倉庫は倉庫コードで指定する。
    # 按分・業務ガードは画面・バッチと共通で、既存の OrderAllocator を使う
    # （単一倉庫内、ロケーション・棚コードの若い順に自動按分、部分引当はしない）。
    class AllocationsController < BaseController
      before_action :set_order

      # POST /api/v1/orders/:order_number/allocations
      # ボディ: { "warehouse_code": "MAIN" }（必須）
      def create
        return render_create_conflict unless @order.pending?

        warehouse, errors = resolve_warehouse
        return render_unprocessable(errors) if errors.any?

        allocator = OrderAllocator.new(@order, warehouse: warehouse)
        shortages = allocator.plans.reject { |plan| plan[:sufficient] }
        return render_unprocessable(shortage_errors(shortages)) if shortages.any?

        allocator.allocate!
        render json: allocation_json(@order.reload), status: :created
      rescue OrderAllocator::InvalidStatus => e
        render json: { errors: [ e.message ] }, status: :conflict
      rescue OrderAllocator::InsufficientStock => e
        render_unprocessable([ e.message ])
      end

      # DELETE /api/v1/orders/:order_number/allocations
      # 引当を取り消して注文を未出荷に戻す。箱割り済み以降は取り消せない。
      def destroy
        return render_destroy_conflict unless @order.allocated?

        OrderAllocator.new(@order).release!
        render json: allocation_json(@order.reload)
      rescue OrderAllocator::InvalidStatus => e
        render json: { errors: [ e.message ] }, status: :conflict
      end

      private

      def set_order
        # ネストしたルートのため、注文番号は order_order_number で渡ってくる
        @order = Order.includes(order_lines: :product)
                      .find_by(order_number: params[:order_order_number])
        return if @order

        render json: { errors: [ "注文番号 #{params[:order_order_number]} の注文が見つかりません" ] },
               status: :not_found
      end

      # 倉庫コードを倉庫マスターで解決する。
      # 戻り値は [倉庫, エラー文字列の配列]。
      def resolve_warehouse
        code = params[:warehouse_code].to_s.strip
        return [ nil, [ "warehouse_code: 倉庫コードを指定してください" ] ] if code.blank?

        warehouse = Warehouse.find_by(code: code)
        return [ nil, [ "warehouse_code: 倉庫コード「#{code}」が存在しません" ] ] unless warehouse

        [ warehouse, [] ]
      end

      # 在庫不足の明細を、商品コード・必要数・引当可能数が分かる形で返す
      def shortage_errors(shortages)
        shortages.map do |plan|
          line = plan[:line]
          "lines: 商品コード「#{line.product.code}」の在庫が不足しています" \
            "（必要数: #{line.quantity}、引当可能数: #{plan[:total_available]}）"
        end
      end

      def allocation_json(order)
        {
          order_number: order.order_number,
          status: order.status,
          recipient_name: order.recipient_name,
          recipient_address: order.recipient_address,
          recipient_phone: order.recipient_phone,
          carrier: order.carrier.presence || "yamato",
          delivery_date: order.delivery_date&.iso8601,
          slip_number: order.slip_number,
          warehouse_code: order.warehouse&.code,
          lines: order.order_lines.map do |line|
            { product_code: line.product.code, product_name: line.product.name,
              quantity: line.quantity }
          end,
          allocations: order.allocations.ordered.map do |alloc|
            { product_code: alloc.stock.product.code, quantity: alloc.quantity,
              location_code: alloc.stock.shelf.location.code,
              shelf_code: alloc.stock.shelf.code }
          end
        }
      end

      def render_create_conflict
        reason =
          case @order.status
          when "allocated"
            "注文 #{@order.order_number} は既に引当済みです"
          when "packed"
            "箱割り済みの注文は引当できません"
          when "shipped"
            "出荷済みの注文は引当できません"
          when "cancelled"
            "キャンセル済みの注文は引当できません"
          end
        render json: { errors: [ reason ] }, status: :conflict
      end

      def render_destroy_conflict
        reason =
          case @order.status
          when "pending"
            "注文 #{@order.order_number} は引当されていません"
          when "packed"
            "箱割り済みの注文の引当は取り消せません。先に箱割りを取り消してください"
          when "shipped"
            "出荷済みの注文の引当は取り消せません"
          when "cancelled"
            "キャンセル済みの注文の引当は取り消せません"
          end
        render json: { errors: [ reason ] }, status: :conflict
      end

      def render_unprocessable(errors)
        render json: { errors: errors }, status: :unprocessable_entity
      end
    end
  end
end
