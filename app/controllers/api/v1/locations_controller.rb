# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用のロケーションマスターAPI。倉庫配下の階層形で、
    # 識別子は倉庫コードとロケーションコードの組を使う。
    # ロケーションコードの一意性は倉庫単位（モデル側の検証どおり）。
    # コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    # 親倉庫はURLで決まるため、ボディで warehouse_id は受け付けない。
    class LocationsController < BaseController
      before_action :set_parent_warehouse
      before_action -> { set_parent_location(:code) }, only: %i[show update destroy]

      # GET /api/v1/warehouses/:warehouse_code/locations
      def index
        locations, pagination = paginate(@warehouse.locations.ordered)
        render json: { locations: locations.map { |location| LocationSerializer.new(location).as_json },
                       pagination: pagination }
      end

      # POST /api/v1/warehouses/:warehouse_code/locations
      def create
        location = @warehouse.locations.new(location_params)
        if location.save
          render json: LocationSerializer.new(location).as_json, status: :created
        else
          render_unprocessable(model_errors(location))
        end
      end

      # GET /api/v1/warehouses/:warehouse_code/locations/:code
      def show
        render json: LocationSerializer.new(@location).as_json
      end

      # PATCH /api/v1/warehouses/:warehouse_code/locations/:code
      # 送られた項目だけを更新する。ロケーションコードは変更不可。
      def update
        if @location.update(location_params.except(:code))
          render json: LocationSerializer.new(@location).as_json
        else
          render_unprocessable(model_errors(@location))
        end
      end

      # DELETE /api/v1/warehouses/:warehouse_code/locations/:code
      # 物理削除。棚が存在するロケーションはモデル側のガードで失敗し、
      # 理由を 409 で返す。
      def destroy
        if @location.destroy
          render json: LocationSerializer.new(@location).as_json
        else
          render_conflict_errors(model_errors(@location))
        end
      end

      private

      def location_params
        params.permit(:code, :name, :priority)
      end
    end
  end
end
