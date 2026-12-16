# frozen_string_literal: true

module Api
  module V1
    # 明細入力（注文は sales_code、入庫は sku + quantity の配列）を解決する。
    # 明細コードを商品特性で解決し、数量を検証する。
    # 戻り値は [解決済み明細 [{ product_variant_id:, quantity: }], エラー文字列の配列]。
    # 同じコードが複数行ある場合は画面・CSVと同じく合算する。
    # エラーは行番号で特定できる形にする。
    class OrderLinesResolver
      def self.call(raw_lines, code_field: :sales_code)
        new(raw_lines, code_field: code_field).call
      end

      def initialize(raw_lines, code_field: :sales_code)
        @raw_lines = raw_lines
        @code_field = code_field
      end

      def call
        @errors = []
        @merged = {}
        Array(@raw_lines).each_with_index do |line, index|
          resolve_line(line, index)
        end
        lines = @merged.map { |product_variant_id, quantity| { product_variant_id: product_variant_id, quantity: quantity } }
        [ lines, @errors ]
      end

      private

      # 1行を検証し、問題なければ @merged に合算する。問題があれば @errors に積む。
      def resolve_line(line, index)
        unless line.is_a?(ActionController::Parameters) || line.is_a?(Hash)
          @errors << "lines[#{index}]: 形式が不正です"
          return
        end

        variant = find_variant(line, index)
        return if variant.nil?

        quantity = parse_quantity(line, index)
        return if quantity.nil?

        @merged[variant.id] = (@merged[variant.id] || 0) + quantity
      end

      def find_variant(line, index)
        code = line[@code_field].to_s.strip
        variant = code.present? && ProductVariant.includes(:product, :product_registry)
                                                 .find_by(@code_field => code)
        return variant if variant

        label = @code_field == :sku ? "SKU" : "販売用商品CD"
        @errors << "lines[#{index}].#{@code_field}: #{label}「#{code}」が存在しません"
        nil
      end

      def parse_quantity(line, index)
        quantity = begin
          Integer(line[:quantity])
        rescue ArgumentError, TypeError
          nil
        end
        return quantity if quantity&.positive?

        @errors << "lines[#{index}].quantity: は1以上の整数で入力してください"
        nil
      end
    end
  end
end
