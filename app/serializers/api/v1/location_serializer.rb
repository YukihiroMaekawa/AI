# frozen_string_literal: true

module Api
  module V1
    # ロケーションマスターAPIのレスポンス形式。
    # 識別子は倉庫コードとロケーションコードの組で、親の倉庫コードも含める。
    class LocationSerializer
      def initialize(location)
        @location = location
      end

      def as_json
        {
          code: @location.code,
          name: @location.name,
          priority: @location.priority,
          warehouse_code: @location.warehouse.code
        }
      end
    end
  end
end
