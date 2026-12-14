# frozen_string_literal: true

module SerializerTypes
  # シリアライザの値の式とキー名から TypeScript 型を推論する。
  # 式から決まるもの（述語・iso8601・join・map 等）を優先し、
  # 決まらないものはキー名の慣習で補う。null 可否のように
  # 式とキー名だけでは決まらないものは Generator::OVERRIDES で明示する。
  module TypeInference
    BOOLEAN_KEYS = %w[
      enabled mail_delivery cool_delivery fragile hazardous coupon
      all_customers no_history succeeded staff exported ready returned
      shipped consolidated mailable inspected expiring_soon
    ].freeze

    STRING_KEYS = %w[
      status kind category carrier classification subject body email phone
      address url event channel feature action result field sender_type
      discount_type secret name code label qr_svg suggestion rank_label
    ].freeze

    NUMBER_PATTERN = /\A(
      id|.*_id|.*_count|quantity|.*_quantity|amount|.*_amount|price|.*_price|
      points|.*_points|.*_percent|tax_rate|weight_grams|volume_rate|
      low_stock_threshold|location_priority|status_code|response_code|
      attempt_number|discount_value|usage_count|point_balance|balance_after|
      signed_points|rank|point_rate_percent|cumulative_purchase_amount|
      subtotal|tax_total|discount_total|stock_before|stock_after|
      duration_seconds|days_overdue|expiring_soon_points|total
    )\z/x

    module_function

    # 式からスカラー型を推論する。決まらなければキー名で補い、
    # それでも決まらなければ "unknown" を返す（生成結果で目立つため）。
    def scalar_type(node, key, generator, context)
      from_expression(node, key, generator, context) || from_key(key) || "unknown"
    end

    def from_expression(node, key, generator, context)
      case node
      when Prism::StringNode, Prism::InterpolatedStringNode then "string"
      when Prism::IntegerNode, Prism::FloatNode then "number"
      when Prism::TrueNode, Prism::FalseNode then "boolean"
      when Prism::NilNode then "null"
      when Prism::SymbolNode then "string"
      when Prism::OrNode then or_type(node, key, generator, context)
      when Prism::IfNode then union_type(node, key, generator, context)
      when Prism::CallNode then call_type(node, key, generator, context)
      when Prism::LocalVariableReadNode then context[:locals][node.name]&.dig(:scalar)
      end
    end

    def or_type(node, key, generator, context)
      right = node.right
      if right.is_a?(Prism::StringNode)
        # `volume_rate || ""`（フォーム初期値）は number | string、
        # `email || ""` や `ends_on&.iso8601 || ""` は string
        left = scalar_type(node.left, key, generator, context).sub(" | null", "")
        return "string" if left == "string" || left == "unknown"

        return "#{left} | string"
      end
      return "#{from_key(key) || 'unknown'}[]" if right.is_a?(Prism::ArrayNode)

      scalar_type(node.left, key, generator, context)
    end

    def union_type(node, key, generator, context)
      branches = [ node.statements, node.subsequent ].compact.map do |branch|
        statements = branch.is_a?(Prism::ElseNode) ? branch.statements : branch
        statement = statements.is_a?(Prism::StatementsNode) ? statements.body.last : statements
        statement ? scalar_type(statement, key, generator, context) : "null"
      end
      # null は末尾に寄せる（`x ? nil : y` でも `y | null` と書く）
      branches.uniq.sort_by { |type| type == "null" ? 1 : 0 }.join(" | ")
    end

    def call_type(node, key, generator, context)
      name = node.name.to_s
      return "boolean" if name.end_with?("?") || %w[== != < > <= >=].include?(name)
      return "boolean" if name == "!" && node.receiver
      return date_type(node) if %w[iso8601 strftime].include?(name)
      return "string" if name == "join"
      return "number" if %w[size count length to_i to_f round].include?(name)
      return "number" if %w[+ - * /].include?(name) && node.receiver
      return "string | null" if name == "format_time"
      return index_type(node, key) if name == "[]"
      return sibling_type(node, key, generator, context) if node.receiver.nil?

      nil
    end

    # &. を含むチェーンは nil になりうる日時文字列として扱う
    def date_type(node)
      current = node
      while current.is_a?(Prism::CallNode)
        return "string | null" if current.call_operator == "&."

        current = current.receiver
      end
      "string"
    end

    def index_type(node, key)
      argument = node.arguments&.arguments&.first
      inner_key = argument.is_a?(Prism::SymbolNode) ? argument.value : key
      from_key(inner_key)
    end

    # 同じクラス内のスカラーを返す補助メソッド（target_label 等）は
    # 本体を評価し、決まらなければキー名で補う
    def sibling_type(node, key, generator, context)
      descriptor = generator.evaluate_method(context[:klass], node.name, context, key)
      descriptor && descriptor[:kind] == :scalar ? descriptor[:type] : from_key(key)
    end

    def from_key(key)
      return nil if key.nil?

      key = key.to_s
      return "boolean" if BOOLEAN_KEYS.include?(key)
      return "string[]" if key.end_with?("_labels") || %w[events order_numbers].include?(key)
      return "number[]" if key.end_with?("_ids")
      return "number" if NUMBER_PATTERN.match?(key)
      return "string" if STRING_KEYS.include?(key)
      return "string" if key.match?(/(_label|_name|_code|_number|_at|_on|_date|_address|_contact|_type|_url)\z/)

      nil
    end
  end
end
