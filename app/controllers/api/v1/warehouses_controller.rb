# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の倉庫マスターAPI。識別子は内部IDではなく倉庫コード。
    # 倉庫コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    # ロケーションが存在する倉庫は削除できず、理由を409で返す。
    class WarehousesController < BaseController
      include MasterCrud

      api_master_crud Warehouse, serializer: WarehouseSerializer,
                                 collection_key: :warehouses, label: "倉庫",
                                 permitted: %i[code name]
    end
  end
end
