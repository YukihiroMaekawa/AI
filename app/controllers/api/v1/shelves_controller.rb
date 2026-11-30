# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の棚マスターAPI。倉庫 > ロケーション配下の階層形で、
    # 識別子は倉庫コード・ロケーションコード・棚コードの組を使う。
    # 棚コードの一意性はロケーション単位（モデル側の検証どおり）。
    # コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    # 親ロケーションはURLで決まるため、ボディで location_id は受け付けない。
    class ShelvesController < BaseController
      before_action :set_warehouse
      before_action :set_location
      before_action :set_shelf, only: %i[show update destroy]

      # GET /api/v1/warehouses/:warehouse_code/locations/:location_code/shelves
      def index
        shelves, pagination = paginate_scope(@location.shelves.order(:code))
        render json: { shelves: shelves.map { |shelf| shelf_json(shelf) },
                       pagination: pagination }
      end

      # POST /api/v1/warehouses/:warehouse_code/locations/:location_code/shelves
      def create
        shelf = @location.shelves.new(shelf_params)
        if shelf.save
          render json: shelf_json(shelf), status: :created
        else
          render_unprocessable(model_errors(shelf))
        end
      end

      # GET /api/v1/warehouses/:warehouse_code/locations/:location_code/shelves/:code
      def show
        render json: shelf_json(@shelf)
      end

      # PATCH /api/v1/warehouses/:warehouse_code/locations/:location_code/shelves/:code
      # 送られた項目だけを更新する。棚コードは変更不可。
      def update
        if @shelf.update(shelf_params.except(:code))
          render json: shelf_json(@shelf)
        else
          render_unprocessable(model_errors(@shelf))
        end
      end

      # DELETE /api/v1/warehouses/:warehouse_code/locations/:location_code/shelves/:code
      # 物理削除。在庫が存在する棚はモデル側のガードで失敗し、理由を 409 で返す。
      def destroy
        if @shelf.destroy
          render json: shelf_json(@shelf)
        else
          render json: { errors: model_errors(@shelf) }, status: :conflict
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
        @location = @warehouse.locations.find_by(code: params[:location_code])
        return if @location

        render json: { errors: [ "ロケーションコード #{params[:location_code]} のロケーションが見つかりません" ] },
               status: :not_found
      end

      # 親ロケーションの配下から探すため、別ロケーションの棚は 404 になる
      def set_shelf
        @shelf = @location.shelves.find_by(code: params[:code])
        return if @shelf

        render json: { errors: [ "棚コード #{params[:code]} の棚が見つかりません" ] },
               status: :not_found
      end

      def shelf_params
        params.permit(:code, :name)
      end

      def shelf_json(shelf)
        {
          code: shelf.code,
          name: shelf.name,
          warehouse_code: @warehouse.code,
          location_code: @location.code
        }
      end
    end
  end
end
