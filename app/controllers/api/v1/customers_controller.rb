# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の顧客マスターAPI。識別子は内部IDではなく顧客コード。
    # 顧客コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    # ポイント残高は注文処理でのみ増減するため、登録・更新では受け取らない。
    class CustomersController < BaseController
      before_action :set_customer, only: %i[show update destroy]

      # GET /api/v1/customers
      def index
        customers, pagination = paginate(Customer.ordered)
        rank_infos = Customers::CustomerRank.infos_for(customers)
        render json: { customers: customers.map { |customer|
                         CustomerSerializer.new(customer, rank_info: rank_infos[customer.id]).as_json
                       },
                       pagination: pagination }
      end

      # POST /api/v1/customers
      def create
        customer = Customer.new(customer_params)
        if customer.save
          render json: CustomerSerializer.new(customer).as_json, status: :created
        else
          render_unprocessable(model_errors(customer))
        end
      end

      # GET /api/v1/customers/:code
      def show
        render json: CustomerSerializer.new(@customer).as_json
      end

      # PATCH /api/v1/customers/:code
      def update
        if @customer.update(customer_params.except(:code))
          render json: CustomerSerializer.new(@customer).as_json
        else
          render_unprocessable(model_errors(@customer))
        end
      end

      # DELETE /api/v1/customers/:code
      # 注文・ポイント履歴がある顧客はモデル側のガードで失敗し、理由を409で返す。
      def destroy
        if @customer.destroy
          render json: CustomerSerializer.new(@customer).as_json
        else
          render_conflict_errors(model_errors(@customer))
        end
      end

      private

      def set_customer
        @customer = Customer.find_by(code: params[:code])
        return if @customer

        render_not_found("顧客コード #{params[:code]} の顧客が見つかりません")
      end

      def customer_params
        params.permit(:code, :name, :address, :phone, :email)
      end
    end
  end
end
