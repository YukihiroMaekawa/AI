# frozen_string_literal: true

module Api
  module V1
    # 注文APIの明細入力（product_code + quantity の配列）を解決する。
    # 明細の product_code を商品マスターで解決し、数量を検証する。
    # 戻り値は [解決済み明細 [{ product_id:, quantity: }], エラー文字列の配列]。
    # 同じ商品コードが複数行ある場合は画面・CSVと同じく合算する。
    # エラーは行番号で特定できる形にする。
    class OrderLinesResolver
      def self.call(raw_lines)
        new(raw_lines).call
      end

      def initialize(raw_lines)
        @raw_lines = raw_lines
      end

      def call
        @errors = []
        @merged = {}
        Array(@raw_lines).each_with_index do |line, index|
          resolve_line(line, index)
        end
        lines = @merged.map { |product_id, quantity| { product_id: product_id, quantity: quantity } }
        [ lines, @errors ]
      end

      private

      # 1行を検証し、問題なければ @merged に合算する。問題があれば @errors に積む。
      def resolve_line(line, index)
        unless line.is_a?(ActionController::Parameters) || line.is_a?(Hash)
          @errors << "lines[#{index}]: 形式が不正です"
          return
        end

        product = find_product(line, index)
        return if product.nil?

        quantity = parse_quantity(line, index)
        return if quantity.nil?

        @merged[product.id] = (@merged[product.id] || 0) + quantity
      end

      def find_product(line, index)
        code = line[:product_code].to_s.strip
        product = code.present? && Product.find_by(code: code)
        return product if product

        @errors << "lines[#{index}].product_code: 商品コード「#{code}」が存在しません"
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
