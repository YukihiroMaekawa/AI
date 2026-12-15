# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の顧客マスターAPI。識別子は内部IDではなく顧客コード。
    # 顧客コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    # ポイント残高は注文処理でのみ増減するため、登録・更新では受け取らない。
    # 注文・ポイント履歴がある顧客は削除できず、理由を409で返す。
    class CustomersController < BaseController
      include MasterCrud

      api_master_crud Customer, serializer: CustomerSerializer,
                                collection_key: :customers, label: "顧客",
                                permitted: %i[code name address phone email]

      private

      # 一覧ではランク情報をまとめて求め、1件ごとの集計を避ける
      def serialize_master_records(customers)
        rank_infos = Customers::CustomerRank.infos_for(customers)
        customers.map do |customer|
          CustomerSerializer.new(customer, rank_info: rank_infos[customer.id]).as_json
        end
      end
    end
  end
end
