# frozen_string_literal: true

module Api
  module V1
    # 倉庫マスターAPIのレスポンス形式（識別子は倉庫コード）。
    class WarehouseSerializer
      def initialize(warehouse)
        @warehouse = warehouse
      end

      def as_json
        {
          code: @warehouse.code,
          name: @warehouse.name
        }
      end
    end
  end
end
