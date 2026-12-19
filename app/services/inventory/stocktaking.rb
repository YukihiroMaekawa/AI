# frozen_string_literal: true

# 棚卸し（倉庫単位）の名前空間とエラー定義。実行は配下の実行クラス
# （.call）を呼び出し側が直接呼ぶ:
# - 開始: Start、実数入力: RecordCounts、確定: Complete、取消: Cancel
class Inventory::Stocktaking
  # 棚卸し中ではない棚卸しへの操作、未入力明細がある確定など、
  # 業務ルールで止める場合に raise する（文言はそのまま画面に出す）
  class InvalidOperation < StandardError; end
end
