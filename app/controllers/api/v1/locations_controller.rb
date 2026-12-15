# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用のロケーションマスターAPI。倉庫配下の階層形で、
    # 識別子は倉庫コードとロケーションコードの組を使う。
    # ロケーションコードの一意性は倉庫単位（モデル側の検証どおり）。
    # コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    # 親倉庫はURLで決まるため、ボディで warehouse_id は受け付けない。
    # 棚が存在するロケーションは削除できず、理由を409で返す。
    class LocationsController < BaseController
      include MasterCrud

      # 親倉庫を解決してから対象ロケーションを引くため、この順で宣言する
      before_action :set_parent_warehouse
      api_master_crud Location, serializer: LocationSerializer,
                                collection_key: :locations, label: "ロケーション",
                                permitted: %i[code name priority]

      private

      def master_scope
        @warehouse.locations.ordered
      end

      def build_master_record(attributes)
        @warehouse.locations.new(attributes)
      end
    end
  end
end
