# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の仕入先マスターAPI。識別子は内部IDではなく仕入先コード。
    # 仕入先コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    # 入庫予定で使用中の仕入先は削除できず、理由を409で返す。
    class SuppliersController < BaseController
      include MasterCrud

      api_master_crud Supplier, serializer: SupplierSerializer,
                                collection_key: :suppliers, label: "仕入先",
                                permitted: [ :code, :name, :address,
                                             { payment_destinations_attributes:
                                                 %i[id currency address _destroy] } ]

      private

      def master_scope
        Supplier.ordered.includes(:payment_destinations)
      end
    end
  end
end
