# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の仕入先マスターAPI。識別子は内部IDではなく仕入先コード。
    # 仕入先コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    class SuppliersController < BaseController
      before_action :set_supplier, only: %i[show update destroy]

      # GET /api/v1/suppliers
      def index
        suppliers, pagination = paginate(Supplier.ordered.includes(:payment_destinations))
        render json: { suppliers: suppliers.map { |supplier| SupplierSerializer.new(supplier).as_json },
                       pagination: pagination }
      end

      # POST /api/v1/suppliers
      def create
        supplier = Supplier.new(supplier_params)
        if supplier.save
          render json: SupplierSerializer.new(supplier).as_json, status: :created
        else
          render_unprocessable(model_errors(supplier))
        end
      end

      # GET /api/v1/suppliers/:code
      def show
        render json: SupplierSerializer.new(@supplier).as_json
      end

      # PATCH /api/v1/suppliers/:code
      # 送られた項目だけを更新する。仕入先コードは変更不可（ボディの値は無視する）。
      def update
        if @supplier.update(supplier_params.except(:code))
          render json: SupplierSerializer.new(@supplier).as_json
        else
          render_unprocessable(model_errors(@supplier))
        end
      end

      # DELETE /api/v1/suppliers/:code
      # 物理削除。入庫予定で使用中の仕入先はモデル側のガードで失敗し、
      # 理由を 409 で返す。
      def destroy
        if @supplier.destroy
          render json: SupplierSerializer.new(@supplier).as_json
        else
          render_conflict_errors(model_errors(@supplier))
        end
      end

      private

      def set_supplier
        @supplier = Supplier.find_by(code: params[:code])
        return if @supplier

        render_not_found("仕入先コード #{params[:code]} の仕入先が見つかりません")
      end

      def supplier_params
        params.permit(:code, :name, :address,
                      payment_destinations_attributes: %i[id currency address _destroy])
      end
    end
  end
end
