# frozen_string_literal: true

require "prism"
require_relative "type_inference"

module SerializerTypes
  # app/serializers/*.rb（画面用シリアライザ）のハッシュ組み立てを
  # Prism で静的解析し、フロントエンド用の TypeScript 型を生成する。
  #
  # シリアライザを正（SSoT）とし、生成物
  # app/frontend/types/serializers.ts は手で編集しない。
  # 再生成は `bin/rails serializer_types:generate`、
  # 生成漏れは spec/unit/serializer_type_generator_spec.rb が検知する。
  #
  # 対象外:
  # - app/serializers/api/v1（公開APIの外部契約。フロントは使わない）
  # - コントローラが直接組み立てる props（シリアライザ化されていないもの）
  class Generator
    SERIALIZER_DIR = "app/serializers"
    OUTPUT_PATH = "app/frontend/types/serializers.ts"

    # 式とキー名だけでは決まらない型（主に null 可否）の明示。
    # キーは "クラス名#メソッド.項目"（入れ子は項目をドットでつなぐ）。
    TAX_BREAKDOWN = "{ tax_rate: number; taxable_amount: number; tax_amount: number }[]"
    OVERRIDES = {
      "OrderSerializer#base.customer_code" => "string",
      "OrderSerializer#base.customer_name" => "string",
      "OrderSerializer#base.customer_label" => "string",
      "OrderSerializer#base.delivery_date" => "string",
      "OrderSerializer#base.warehouse_id" => "number | null",
      "OrderSerializer#base.warehouse_label" => "string | null",
      "OrderSerializer#base.subtotal" => "number | null",
      "OrderSerializer#base.tax_breakdown" => TAX_BREAKDOWN,
      "OrderSerializer#base.tax_total" => "number | null",
      "OrderSerializer#base.total_amount" => "number | null",
      "OrderSerializer#lines.unit_price" => "number | null",
      "OrderSerializer#lines.amount" => "number | null",
      "OrderSerializer#lines.coupon_code" => "string | null",
      "OrderSerializer#lines.coupon_discount_amount" => "number | null",
      "PurchaseOrderSerializer#base.order_date" => "string",
      "PurchaseOrderSerializer#base.desired_delivery_date" => "string",
      "PurchaseOrderSerializer#base.tax_breakdown" => TAX_BREAKDOWN,
      "CouponSerializer#base.starts_on" => "string",
      "InboundScheduleSerializer#base.scheduled_date" => "string",
      "InboundScheduleSerializer#receiving_lines.shelf_id" => "number | null",
      "InboundScheduleSerializer#receiving_lines.shelf_label" => "string | null",
      "InquirySerializer#base.order_id" => "number | null",
      "InquirySerializer#base.order_number" => "string | null",
      "InquirySerializer#base.received_at" => "string",
      "InquirySerializer#base.updated_at" => "string",
      "InquirySerializer#messages.created_at" => "string",
      "CustomerSerializer#detail.point_transactions.order_number" => "string | null",
      "CustomerSerializer#detail.point_transactions.reason" => "string | null",
      "AuditLogSerializer#summary.occurred_at" => "string",
      "AuditLogSerializer#summary.subject_label" => "string | null",
      "AuditLogSerializer#summary.ip_address" => "string | null",
      "AuditLogSerializer#summary.user_label" => "string | null",
      "AuditLogSerializer#summary.status_code" => "number | null",
      "AuditLogSerializer#summary.batch_run_id" => "number | null",
      "AuditLogSerializer#summary.error" => "string | null",
      "BatchRunSerializer#summary.error_message" => "string | null",
      "BatchRunSerializer#summary.created_at" => "string",
      "BatchRunSerializer#summary.duration_seconds" => "number | null",
      "BatchRunSerializer#summary.details" => "unknown[]",
      "CustomerMailSerializer#summary.created_at" => "string",
      "CustomerMailSerializer#detail.deliveries.error_message" => "string | null",
      "ProductSerializer#base.category" => "string | null",
      "ProductSerializer#base.default_supplier_id" => "number | null",
      "ProductSerializer#base.default_supplier_label" => "string | null",
      "ProductSerializer#base.volume_rate" => "number | null",
      "ProductSerializer#base.low_stock_threshold" => "number | null",
      "ProductSerializer#base.price" => "number | null",
      "ProductSerializer#base.units_per_box" => "number | null",
      "WebhookSerializer#delivery.subject_label" => "string | null",
      "WebhookSerializer#delivery.last_response_code" => "number | null",
      "WebhookSerializer#delivery.last_error" => "string | null",
      "WebhookSerializer#delivery.created_at" => "string",
      "WebhookSerializer#attempt.response_code" => "number | null",
      "WebhookSerializer#attempt.error_message" => "string | null",
      "WebhookSerializer#attempt.attempted_at" => "string",
      "AbcAnalysisSerializer#row.suggestion" => "string | null",
      "AbcAnalysisSerializer#row.suggestion_label" => "string | null",
      "ShortageSimulationSerializer#result.in_time" => "boolean | null",
      "ShortageSimulationSerializer#result.shortages" =>
        "{ product_code: string; product_name: string; " \
        "required_quantity: number; shortage_quantity: number }[]",
      "PackingRunSerializer#summary.packed_at" => "string",
      "PackingRunSerializer#picking.packed_at" => "string"
    }.freeze

    # 公開メソッドだが画面 props の形ではない補助メソッド
    EXCLUDED_METHODS = {
      "AuditLogSerializer" => %w[changes_for],
      "LineSummary" => %w[with_lines]
    }.freeze

    def initialize(root)
      @root = root
      @classes = {}
      load_serializers
    end

    def generate
      sections = @classes.keys.sort.flat_map { |name| export_types(name) }
      header + sections.join("\n")
    end

    def write!
      path = File.join(@root, OUTPUT_PATH)
      File.write(path, generate)
      path
    end

    # 同じクラス（または include したモジュール）のメソッドを評価する。
    # 見つからなければ nil。循環参照は depth で止める。
    def evaluate_method(klass_name, method_name, context, key = nil)
      return nil if context[:depth] > 8
      # BoxLinesSerializer#lines はブロックで項目を足す形のため、
      # 共通部（AllocationBase）と任意項目の交差として表す
      if klass_name == "BoxLinesSerializer" && method_name.to_s == "lines"
        element = { kind: :scalar, type: "AllocationBase & Record<string, unknown>" }
        return { kind: :array, element: element }
      end

      definition = find_method(klass_name, method_name)
      return nil unless definition

      # private な補助メソッド（serialize_* 等）は呼び出し側の項目パスを
      # 引き継ぎ、OVERRIDES を入れ子の項目にも効かせる
      path = definition[:public] ? "#{klass_name}##{method_name}" : context[:path]
      evaluate_body(definition[:node], context.merge(
        klass: klass_name, method: method_name, locals: {}, depth: context[:depth] + 1,
        path: path, key: key
      ))
    end

    private

    def header
      <<~HEADER
        // このファイルは自動生成です。手で編集しないでください。
        // 正は app/serializers/*.rb（画面用シリアライザ）で、
        // `bin/rails serializer_types:generate` で再生成します。
        // 生成漏れは spec/unit/serializer_type_generator_spec.rb が検知します。

      HEADER
    end

    def load_serializers
      Dir[File.join(@root, SERIALIZER_DIR, "*.rb")].sort.each do |path|
        program = Prism.parse_file(path).value
        program.statements.body.each { |node| register_class(node) }
      end
    end

    def register_class(node)
      return unless node.is_a?(Prism::ClassNode) || node.is_a?(Prism::ModuleNode)

      name = node.constant_path.slice
      entry = { methods: {}, includes: [] }
      visibility = :public
      Array(node.body&.body).each do |child|
        visibility = register_child(entry, child, visibility)
      end
      @classes[name] = entry
    end

    def register_child(entry, child, visibility)
      case child
      when Prism::DefNode
        entry[:methods][child.name.to_s] = { node: child, public: visibility == :public }
      when Prism::CallNode
        return handle_class_call(entry, child, visibility)
      end
      visibility
    end

    def handle_class_call(entry, child, visibility)
      case child.name
      when :private then :private
      when :public then :public
      when :private_class_method
        mark_private(entry, child)
        visibility
      when :include
        entry[:includes] << child.arguments.arguments.first.slice
        visibility
      else
        visibility
      end
    end

    def mark_private(entry, child)
      child.arguments.arguments.each do |argument|
        method = entry[:methods][argument.value.to_s]
        method[:public] = false if method
      end
    end

    def find_method(klass_name, method_name)
      entry = @classes[klass_name]
      return nil unless entry

      entry[:methods][method_name.to_s] ||
        entry[:includes].filter_map { |mod| @classes.dig(mod, :methods, method_name.to_s) }.first
    end

    def export_types(klass_name)
      entry = @classes[klass_name]
      names = entry[:methods].select { |_, m| m[:public] }.keys
      names += entry[:includes].flat_map do |mod|
        @classes[mod][:methods].select { |_, m| m[:public] }.keys
      end
      names.uniq.sort.filter_map do |method_name|
        next if method_name == "initialize"
        next if EXCLUDED_METHODS.fetch(klass_name, []).include?(method_name)

        descriptor = evaluate_method(klass_name, method_name, base_context(klass_name))
        next unless descriptor && %i[object array].include?(descriptor[:kind])

        render_type(type_name(klass_name, method_name), descriptor)
      end
    end

    def base_context(klass_name)
      { klass: klass_name, method: nil, locals: {}, depth: 0, path: klass_name }
    end

    def type_name(klass_name, method_name)
      base = klass_name.sub(/Serializer\z/, "")
      return base if method_name == "as_json"

      "#{base}#{method_name.split('_').map(&:capitalize).join}"
    end

    # メソッド本体を評価し、戻り値の形（descriptor）を返す
    def evaluate_body(def_node, context)
      statements = def_node.body ? def_node.body.body : []
      result = nil
      statements.each do |statement|
        result = evaluate_statement(statement, context)
      end
      # スカラーを返す補助メソッドは呼び出し側のキー名で型を補う
      if result && result[:kind] == :scalar && result[:type] == "unknown" && context[:key]
        result = { kind: :scalar, type: TypeInference.from_key(context[:key]) || "unknown" }
      end
      result
    end

    def evaluate_statement(statement, context)
      case statement
      when Prism::LocalVariableWriteNode
        descriptor = evaluate_expression(statement.value, context, nil)
        context[:locals][statement.name] = descriptor
        descriptor
      when Prism::IfNode, Prism::UnlessNode
        apply_conditional_assignment(statement, context)
        nil
      else
        evaluate_expression(statement, context, nil)
      end
    end

    # `data[:details] = ... if with_details` のような条件付き追加は
    # 任意項目（?）として取り込む
    def apply_conditional_assignment(node, context)
      inner = node.statements&.body&.first
      return unless inner.is_a?(Prism::CallNode) && inner.name == :[]=

      target = inner.receiver
      return unless target.is_a?(Prism::LocalVariableReadNode)

      descriptor = context[:locals][target.name]
      return unless descriptor && descriptor[:kind] == :object

      key = inner.arguments.arguments.first.value.to_s
      descriptor[:fields][key] = field_type(inner.arguments.arguments[1], key, context)
      descriptor[:optional] << key
    end

    def evaluate_expression(node, context, key)
      case node
      when Prism::HashNode, Prism::KeywordHashNode
        object_descriptor(node, context)
      when Prism::CallNode
        call_descriptor(node, context, key)
      when Prism::LocalVariableReadNode
        context[:locals][node.name] || scalar_descriptor(node, key, context)
      else
        scalar_descriptor(node, key, context)
      end
    end

    def scalar_descriptor(node, key, context)
      { kind: :scalar, type: TypeInference.scalar_type(node, key, self, context) }
    end

    def object_descriptor(hash_node, context)
      fields = {}
      hash_node.elements.each do |element|
        case element
        when Prism::AssocNode
          key = element.key.value.to_s
          fields[key] = field_type(element.value, key, context)
        when Prism::AssocSplatNode
          spread = evaluate_expression(element.value, context, nil)
          fields.merge!(spread[:fields]) if spread && spread[:kind] == :object
        end
      end
      { kind: :object, fields: fields, optional: [] }
    end

    def field_type(node, key, context)
      override = OVERRIDES["#{context[:path]}.#{key}"]
      return { kind: :scalar, type: override } if override

      evaluate_expression(node, context.merge(path: "#{context[:path]}.#{key}"), key)
    end

    def call_descriptor(node, context, key)
      case node.name
      when :merge then merge_descriptor(node, context)
      when :slice then slice_descriptor(node, context)
      when :map then map_descriptor(node, context, key)
      when :lines
        if node.receiver
          box_lines_descriptor(node, context) || scalar_descriptor(node, key, context)
        else
          serializer_call_descriptor(node, context, key) || scalar_descriptor(node, key, context)
        end
      else
        serializer_call_descriptor(node, context, key) || scalar_descriptor(node, key, context)
      end
    end

    def merge_descriptor(node, context)
      base = evaluate_expression(node.receiver, context, nil)
      addition = node.arguments.arguments.first
      added = addition ? object_descriptor(addition, context) : { fields: {} }
      return added unless base && base[:kind] == :object

      { kind: :object, fields: base[:fields].merge(added[:fields]),
        optional: base[:optional] - added[:fields].keys }
    end

    def slice_descriptor(node, context)
      base = evaluate_expression(node.receiver, context, nil)
      return scalar_descriptor(node, nil, context) unless base && base[:kind] == :object

      keys = node.arguments.arguments.map { |arg| arg.value.to_s }
      { kind: :object, fields: base[:fields].slice(*keys), optional: [] }
    end

    def map_descriptor(node, context, key)
      if node.block.is_a?(Prism::BlockArgumentNode)
        symbol = node.block.expression.value.to_s
        element = { kind: :scalar, type: TypeInference.from_key(symbol) || "unknown" }
        return { kind: :array, element: element }
      end
      return scalar_descriptor(node, key, context) unless node.block.is_a?(Prism::BlockNode)

      body = node.block.body.body.last
      { kind: :array, element: evaluate_expression(body, context, nil) }
    end

    # BoxLinesSerializer#lines は AllocationSerializer.base に
    # ブロックのハッシュを merge した行の配列を返す
    def box_lines_descriptor(node, context)
      return nil unless serializer_receiver?(node.receiver, "BoxLinesSerializer")
      return nil unless node.block.is_a?(Prism::BlockNode)

      base = evaluate_method("AllocationSerializer", "base", context)
      addition = evaluate_expression(node.block.body.body.last, context, nil)
      fields = base[:fields].merge(addition[:fields])
      { kind: :array, element: { kind: :object, fields: fields, optional: [] } }
    end

    def serializer_receiver?(node, klass_name)
      node.is_a?(Prism::CallNode) && node.name == :new &&
        node.receiver.is_a?(Prism::ConstantReadNode) && node.receiver.name.to_s == klass_name
    end

    # 他シリアライザのメソッド呼び出しと、同じクラスのメソッド呼び出し
    def serializer_call_descriptor(node, context, key = nil)
      if node.receiver.nil?
        return evaluate_method(context[:klass], node.name, context, key)
      end
      if node.receiver.is_a?(Prism::ConstantReadNode) && @classes.key?(node.receiver.name.to_s)
        return evaluate_method(node.receiver.name.to_s, node.name, context)
      end
      if node.receiver.is_a?(Prism::CallNode) && node.receiver.name == :new &&
         node.receiver.receiver.is_a?(Prism::ConstantReadNode) &&
         @classes.key?(node.receiver.receiver.name.to_s)
        return evaluate_method(node.receiver.receiver.name.to_s, node.name, context)
      end

      nil
    end

    def render_type(name, descriptor)
      "export type #{name} = #{render_descriptor(descriptor, 0)}\n"
    end

    def render_descriptor(descriptor, indent)
      case descriptor[:kind]
      when :scalar then render_scalar(descriptor[:type], indent)
      when :array then "#{render_element(descriptor[:element], indent)}[]"
      when :object then render_object(descriptor, indent)
      end
    end

    # 長いインラインオブジェクト型（OVERRIDES の税内訳・欠品明細）は
    # Prettier の整形に合わせて項目ごとに改行する
    def render_scalar(type, indent)
      match = type.match(/\A\{ (.+) \}(\[\])?\z/)
      return type unless match && type.length + indent * 2 > 90

      pad = "  " * (indent + 1)
      fields = match[1].split("; ").map { |field| "#{pad}#{field}" }
      "{\n#{fields.join("\n")}\n#{'  ' * indent}}#{match[2]}"
    end

    def render_element(element, indent)
      return render_descriptor(element, indent) unless element[:kind] == :scalar &&
        element[:type].match?(/ [|&] /)

      "(#{element[:type]})"
    end

    def render_object(descriptor, indent)
      pad = "  " * (indent + 1)
      lines = descriptor[:fields].map do |key, field|
        optional = descriptor[:optional].include?(key) ? "?" : ""
        "#{pad}#{key}#{optional}: #{render_descriptor(field, indent + 1)}"
      end
      "{\n#{lines.join("\n")}\n#{'  ' * indent}}"
    end
  end
end
