# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の倉庫マスターAPI。識別子は内部IDではなく倉庫コード。
    # 倉庫コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    class WarehousesController < BaseController
      before_action :set_warehouse, only: %i[show update destroy]

      # GET /api/v1/warehouses
      def index
        warehouses, pagination = paginate_scope(Warehouse.ordered)
        render json: { warehouses: warehouses.map { |warehouse| warehouse_json(warehouse) },
                       pagination: pagination }
      end

      # POST /api/v1/warehouses
      def create
        warehouse = Warehouse.new(warehouse_params)
        if warehouse.save
          render json: warehouse_json(warehouse), status: :created
        else
          render_unprocessable(model_errors(warehouse))
        end
      end

      # GET /api/v1/warehouses/:code
      def show
        render json: warehouse_json(@warehouse)
      end

      # PATCH /api/v1/warehouses/:code
      # 送られた項目だけを更新する。倉庫コードは変更不可（ボディの値は無視する）。
      def update
        if @warehouse.update(warehouse_params.except(:code))
          render json: warehouse_json(@warehouse)
        else
          render_unprocessable(model_errors(@warehouse))
        end
      end

      # DELETE /api/v1/warehouses/:code
      # 物理削除。ロケーションが存在する倉庫はモデル側のガードで失敗し、
      # 理由を 409 で返す。
      def destroy
        if @warehouse.destroy
          render json: warehouse_json(@warehouse)
        else
          render json: { errors: model_errors(@warehouse) }, status: :conflict
        end
      end

      private

      def set_warehouse
        @warehouse = Warehouse.find_by(code: params[:code])
        return if @warehouse

        render json: { errors: [ "倉庫コード #{params[:code]} の倉庫が見つかりません" ] },
               status: :not_found
      end

      def warehouse_params
        params.permit(:code, :name)
      end

      def warehouse_json(warehouse)
        {
          code: warehouse.code,
          name: warehouse.name
        }
      end
    end
  end
end
