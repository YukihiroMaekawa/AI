# frozen_string_literal: true

module Api
  module V1
    # 棚マスターAPIのレスポンス形式。
    # 識別子は倉庫コード・ロケーションコード・棚コードの組で、親のコードも含める。
    class ShelfSerializer
      def initialize(shelf)
        @shelf = shelf
      end

      def as_json
        {
          code: @shelf.code,
          name: @shelf.name,
          warehouse_code: @shelf.location.warehouse.code,
          location_code: @shelf.location.code
        }
      end
    end
  end
end
