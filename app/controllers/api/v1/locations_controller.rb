# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用のロケーションマスターAPI。倉庫配下の階層形で、
    # 識別子は倉庫コードとロケーションコードの組を使う。
    # ロケーションコードの一意性は倉庫単位（モデル側の検証どおり）。
    # コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    # 親倉庫はURLで決まるため、ボディで warehouse_id は受け付けない。
    class LocationsController < BaseController
      before_action :set_warehouse
      before_action :set_location, only: %i[show update destroy]

      # GET /api/v1/warehouses/:warehouse_code/locations
      def index
        locations, pagination = paginate_scope(@warehouse.locations.ordered)
        render json: { locations: locations.map { |location| location_json(location) },
                       pagination: pagination }
      end

      # POST /api/v1/warehouses/:warehouse_code/locations
      def create
        location = @warehouse.locations.new(location_params)
        if location.save
          render json: location_json(location), status: :created
        else
          render_unprocessable(model_errors(location))
        end
      end

      # GET /api/v1/warehouses/:warehouse_code/locations/:code
      def show
        render json: location_json(@location)
      end

      # PATCH /api/v1/warehouses/:warehouse_code/locations/:code
      # 送られた項目だけを更新する。ロケーションコードは変更不可。
      def update
        if @location.update(location_params.except(:code))
          render json: location_json(@location)
        else
          render_unprocessable(model_errors(@location))
        end
      end

      # DELETE /api/v1/warehouses/:warehouse_code/locations/:code
      # 物理削除。棚が存在するロケーションはモデル側のガードで失敗し、
      # 理由を 409 で返す。
      def destroy
        if @location.destroy
          render json: location_json(@location)
        else
          render json: { errors: model_errors(@location) }, status: :conflict
        end
      end

      private

      def set_warehouse
        @warehouse = Warehouse.find_by(code: params[:warehouse_code])
        return if @warehouse

        render json: { errors: [ "倉庫コード #{params[:warehouse_code]} の倉庫が見つかりません" ] },
               status: :not_found
      end

      # 親倉庫の配下から探すため、別倉庫のロケーションは 404 になる
      def set_location
        @location = @warehouse.locations.find_by(code: params[:code])
        return if @location

        render json: { errors: [ "ロケーションコード #{params[:code]} のロケーションが見つかりません" ] },
               status: :not_found
      end

      def location_params
        params.permit(:code, :name)
      end

      def location_json(location)
        {
          code: location.code,
          name: location.name,
          warehouse_code: location.warehouse.code
        }
      end
    end
  end
end
