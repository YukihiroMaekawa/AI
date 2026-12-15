# frozen_string_literal: true

module Api
  module V1
    # 外部システム連携用の棚マスターAPI。倉庫 > ロケーション配下の階層形で、
    # 識別子は倉庫コード・ロケーションコード・棚コードの組を使う。
    # 棚コードの一意性はロケーション単位（モデル側の検証どおり）。
    # コードは変更不可（画面側と同じく、更新時はボディの code を無視する）。
    # 親ロケーションはURLで決まるため、ボディで location_id は受け付けない。
    # 在庫が存在する棚は削除できず、理由を409で返す。
    class ShelvesController < BaseController
      include MasterCrud

      # 親倉庫・親ロケーションを解決してから対象棚を引くため、この順で宣言する
      before_action :set_parent_warehouse
      before_action -> { set_parent_location(:location_code) }
      api_master_crud Shelf, serializer: ShelfSerializer,
                             collection_key: :shelves, label: "棚",
                             permitted: %i[code name]

      private

      # 親ロケーションの配下から探すため、別ロケーションの棚は404になる
      def master_scope
        @location.shelves.order(:code)
      end

      def build_master_record(attributes)
        @location.shelves.new(attributes)
      end
    end
  end
end
