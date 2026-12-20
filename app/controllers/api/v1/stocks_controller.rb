# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の在庫照会API（読み取り専用）。
    # SKUで引当可能数を返し、倉庫別の内訳も持つ。
    # EC 側の在庫表示や販売可否判定での利用を想定する。
    # warehouse_code を指定すると、その倉庫の在庫だけを集計する。
    class StocksController < BaseController
      before_action :set_warehouse, only: %i[index show]

      # GET /api/v1/stocks
      # 全SKUの在庫照会（一覧はSKU順、20件ごとのページング）
      def index
        variants, pagination = paginate(
          ProductVariant.inventory_managed.with_product_and_registry.ordered_by_sku
        )
        render json: { stocks: StockInquiry.new(variants.to_a, warehouse: @warehouse).results,
                       pagination: pagination }
      end

      # GET /api/v1/stocks/:sku
      def show
        variant = ProductVariant.inventory_managed.with_product_and_registry.find_by(sku: params[:sku])
        unless variant
          return render_not_found("SKU #{params[:sku]} の商品特性が見つかりません")
        end

        render json: StockInquiry.new([ variant ], warehouse: @warehouse).results.first
      end

      private

      # warehouse_code は任意。指定された倉庫が存在しない場合は 404
      # （階層形APIの親解決と同じ扱い）
      def set_warehouse
        return if params[:warehouse_code].blank?

        @warehouse = Warehouse.find_by(code: params[:warehouse_code])
        return if @warehouse

        render_not_found("倉庫コード #{params[:warehouse_code]} の倉庫が見つかりません")
      end
    end
  end
end
