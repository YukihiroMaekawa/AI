# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の入庫予定API。識別子は内部IDではなく入庫予定番号。
    # 仕入先・倉庫・明細の商品は各マスターのコードで解決する。
    # 業務ガードは画面側と共通で、変更・削除は「予定」の入庫予定だけに
    # 許可する（削除は画面と同じ物理削除）。
    class InboundSchedulesController < BaseController
      before_action -> { set_inbound_schedule_by_number(:schedule_number) },
                    only: %i[show update destroy]

      # POST /api/v1/inbound_schedules
      def create
        supplier, errors = resolve_supplier(schedule_params[:supplier_code])
        warehouse, warehouse_errors = resolve_warehouse(schedule_params[:warehouse_code])
        lines, line_errors = OrderLinesResolver.call(lines_param_required)
        errors += warehouse_errors + line_errors
        return render_unprocessable(errors) if errors.any?

        schedule = InboundSchedule.new(create_attributes(supplier, warehouse))
        schedule.build_lines(lines)
        if schedule.save
          render json: InboundScheduleSerializer.new(schedule).as_json, status: :created
        else
          render_unprocessable(model_errors(schedule))
        end
      end

      # GET /api/v1/inbound_schedules/:schedule_number
      def show
        render json: InboundScheduleSerializer.new(@schedule).as_json
      end

      # PATCH /api/v1/inbound_schedules/:schedule_number
      # 送られた項目だけを更新する。lines が送られた場合のみ明細を全差し替えする。
      # 入庫予定番号は変更不可（URLの入庫予定番号が正で、ボディの値は無視する）。
      def update
        return render_conflict("変更") unless @schedule.pending?

        attributes, errors = update_attributes
        return render_unprocessable(errors) if errors.any?

        if schedule_params.key?(:lines)
          lines, line_errors = OrderLinesResolver.call(schedule_params[:lines])
          return render_unprocessable(line_errors) if line_errors.any?

          begin
            @schedule.update_with_lines(attributes, lines)
          rescue ActiveRecord::RecordInvalid
            return render_unprocessable(model_errors(@schedule))
          end
        elsif !@schedule.update(attributes)
          return render_unprocessable(model_errors(@schedule))
        end
        render json: InboundScheduleSerializer.new(@schedule.reload).as_json
      end

      # DELETE /api/v1/inbound_schedules/:schedule_number
      # 物理削除（注文APIの論理削除と違い、入庫予定には取消ステータスが
      # 無いため画面と同じ物理削除にする）。入庫済みの入庫予定はモデル側の
      # ガードで失敗し、理由を 409 で返す。
      def destroy
        if @schedule.destroy
          render json: InboundScheduleSerializer.new(@schedule).as_json
        else
          render_conflict_errors(model_errors(@schedule))
        end
      end

      private

      def schedule_params
        params.permit(:schedule_number, :supplier_code, :warehouse_code, :scheduled_date,
                      lines: [ :product_code, :quantity ])
      end

      def create_attributes(supplier, warehouse)
        { schedule_number: schedule_params[:schedule_number],
          supplier: supplier, warehouse: warehouse,
          scheduled_date: schedule_params[:scheduled_date] }
      end

      # 更新用の属性（送られた項目だけ）と、コード解決のエラーを返す。
      # 仕入先・倉庫はコードが送られた場合のみ差し替える。
      def update_attributes
        attributes = {}
        attributes[:scheduled_date] = schedule_params[:scheduled_date] if schedule_params.key?(:scheduled_date)
        errors = []
        if schedule_params.key?(:supplier_code)
          supplier, supplier_errors = resolve_supplier(schedule_params[:supplier_code])
          errors += supplier_errors
          attributes[:supplier] = supplier if supplier
        end
        if schedule_params.key?(:warehouse_code)
          warehouse, warehouse_errors = resolve_warehouse(schedule_params[:warehouse_code])
          errors += warehouse_errors
          attributes[:warehouse] = warehouse if warehouse
        end
        [ attributes, errors ]
      end

      def lines_param_required
        schedule_params[:lines] || []
      end

      # 仕入先コードを仕入先マスターで解決する。
      # 戻り値は [仕入先, エラー文字列の配列]。
      def resolve_supplier(code)
        code = code.to_s.strip
        return [ nil, [ "supplier_code: 仕入先コードを指定してください" ] ] if code.blank?

        supplier = Supplier.find_by(code: code)
        return [ nil, [ "supplier_code: 仕入先コード「#{code}」が存在しません" ] ] unless supplier

        [ supplier, [] ]
      end

      # 倉庫コードを倉庫マスターで解決する。
      # 戻り値は [倉庫, エラー文字列の配列]。
      def resolve_warehouse(code)
        code = code.to_s.strip
        return [ nil, [ "warehouse_code: 倉庫コードを指定してください" ] ] if code.blank?

        warehouse = Warehouse.find_by(code: code)
        return [ nil, [ "warehouse_code: 倉庫コード「#{code}」が存在しません" ] ] unless warehouse

        [ warehouse, [] ]
      end

      # 「予定」でない入庫予定（=入庫済み）への変更ガード。
      # ステータスが2つしかないため、理由は入庫済み決め打ちでよい
      def render_conflict(action)
        render_conflict_errors(
          [ "入庫済みの入庫予定は#{action}できません。先に入庫を取り消してください" ]
        )
      end
    end
  end
end
