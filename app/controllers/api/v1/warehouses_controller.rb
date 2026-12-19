# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の倉庫マスターAPI。識別子は内部IDではなく倉庫コード。
    # 倉庫コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    class WarehousesController < BaseController
      before_action :set_warehouse, only: %i[show update destroy]

      # GET /api/v1/warehouses
      def index
        warehouses, pagination = paginate(Warehouse.ordered)
        render json: { warehouses: warehouses.map { |warehouse| WarehouseSerializer.new(warehouse).as_json },
                       pagination: pagination }
      end

      # POST /api/v1/warehouses
      def create
        warehouse = Warehouse.new(warehouse_params)
        return render_unprocessable(model_errors(warehouse)) unless warehouse.save

        render json: WarehouseSerializer.new(warehouse).as_json, status: :created
      end

      # GET /api/v1/warehouses/:code
      def show
        render json: WarehouseSerializer.new(@warehouse).as_json
      end

      # PATCH /api/v1/warehouses/:code
      # 送られた項目だけを更新する。倉庫コードは変更不可（ボディの値は無視する）。
      def update
        return render_unprocessable(model_errors(@warehouse)) unless @warehouse.update(warehouse_params.except(:code))

        render json: WarehouseSerializer.new(@warehouse).as_json
      end

      # DELETE /api/v1/warehouses/:code
      # 物理削除。ロケーションが存在する倉庫はモデル側のガードで失敗し、
      # 理由を 409 で返す。
      def destroy
        return render_conflict_errors(model_errors(@warehouse)) unless @warehouse.destroy

        render json: WarehouseSerializer.new(@warehouse).as_json
      end

      private

      def set_warehouse
        @warehouse = Warehouse.find_by(code: params[:code])
        return if @warehouse

        render_not_found("倉庫コード #{params[:code]} の倉庫が見つかりません")
      end

      def warehouse_params
        params.permit(:code, :name)
      end
    end
  end
end
