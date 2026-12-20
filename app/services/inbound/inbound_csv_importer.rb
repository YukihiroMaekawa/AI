# frozen_string_literal: true

# 入庫予定CSVの一括取り込み。
# 同じ入庫予定番号の行は1つの入庫予定（ヘッダー）にまとめ、各行が明細になる。
# ヘッダー項目（仕入先・倉庫・入庫予定日）はグループの先頭行の値を使う。
# 仕入先・倉庫はコード、明細はSKUで解決し、明細は画面登録と同じ
# InboundSchedule.normalize_lines で合算してから組み立てる。
# 取り込みの骨格は BaseCsvImporter が担い、ここは入庫予定固有の差分だけを持つ。
class Inbound::InboundCsvImporter < BaseCsvImporter
  HEADERS = %w[
    schedule_number supplier_code warehouse_code scheduled_date sku quantity
  ].freeze

  # グループ化のキーになる番号列
  GROUP_KEY = "schedule_number"
  VARIANT_CODE_HEADER = "sku"
  VARIANT_CODE_ATTRIBUTE = :sku
  VARIANT_CODE_LABEL = "SKU"

  TEMPLATE_ROWS = [
    [ "INB-2026-001", "SUP-001", "MAIN", "2026-12-20", "SKU-001", 10 ],
    [ "INB-2026-001", "SUP-001", "MAIN", "2026-12-20", "SKU-002", 5 ]
  ].freeze

  def preload_product_variants(table)
    @variants_by_code = ProductVariant.inventory_managed
                                      .includes(:product, :product_registry)
                                      .where(sku: column_values(table, VARIANT_CODE_HEADER))
                                      .index_by(&:sku)
  end

  private

  # 仕入先・倉庫コードと既存入庫予定番号を一括で引いておく
  # （グループごとの検索を避ける）
  def preload_references(table)
    @suppliers_by_code = Supplier.where(code: column_values(table, "supplier_code")).index_by(&:code)
    @warehouses_by_code = Warehouse.where(code: column_values(table, "warehouse_code")).index_by(&:code)
    @existing_schedule_numbers =
      InboundSchedule.where(schedule_number: column_values(table, GROUP_KEY))
                     .pluck(:schedule_number).to_set
  end

  def duplicate_record?(first_row)
    @existing_schedule_numbers.include?(first_row["schedule_number"].to_s.strip)
  end

  def duplicate_reason(first_row)
    "入庫予定番号が重複しています: #{first_row['schedule_number']}"
  end

  # 行ごとにSKUと個数を検証し、[{ product_variant_id:, quantity: }, ...] を返す。
  # 同じSKUの合算は InboundSchedule.normalize_lines に委ねる（画面登録と同じ経路）。
  # 検証に失敗した行はスキップとして記録する。
  def collect_lines(rows, result)
    lines = validated_rows(rows, result).map do |variant, quantity|
      { product_variant_id: variant.id, quantity: quantity }
    end
    InboundSchedule.normalize_lines(lines)
  end

  # ヘッダー項目はグループの先頭行から、明細は合算済みの行から組み立てる。
  # 仕入先・倉庫コードが解決できない場合はグループ単位でスキップし、nil を返す。
  def build_record(first_row, lines, result, first_line)
    supplier = @suppliers_by_code[first_row["supplier_code"].to_s.strip]
    warehouse = @warehouses_by_code[first_row["warehouse_code"].to_s.strip]
    return skip_group(
      result, lines.size, first_line, missing_master_reason(first_row, supplier, warehouse)
    ) if supplier.nil? || warehouse.nil?

    schedule = InboundSchedule.new(
      schedule_number: first_row["schedule_number"].to_s.strip,
      supplier: supplier,
      warehouse: warehouse,
      scheduled_date: first_row["scheduled_date"].to_s.strip
    )
    schedule.build_lines(lines)
    schedule
  end

  # 先頭行の仕入先コード・倉庫コードが解決できない場合の理由
  def missing_master_reason(row, supplier, warehouse)
    reasons = []
    reasons << "仕入先コードが存在しません: #{row['supplier_code']}" if supplier.nil?
    reasons << "倉庫コードが存在しません: #{row['warehouse_code']}" if warehouse.nil?
    reasons.join("、")
  end
end
