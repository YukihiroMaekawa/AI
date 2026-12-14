# frozen_string_literal: true

require_relative "unit_helper"
require_relative "../../lib/serializer_types/generator"

# 画面用シリアライザ（正）から生成した TypeScript 型が
# 最新のシリアライザと一致していることを担保する。
# 失敗したら `bin/rails serializer_types:generate` で再生成する。
RSpec.describe SerializerTypes::Generator do
  let(:root) { File.expand_path("../..", __dir__) }
  let(:generated) { described_class.new(root).generate }

  it "生成済みファイルがシリアライザと一致する" do
    path = File.join(root, described_class::OUTPUT_PATH)
    expect(File.read(path, encoding: "UTF-8")).to eq(generated)
  end

  it "注文の基本形に金額と操作可否フラグを含む" do
    expect(generated).to include("export type OrderBase = {")
    expect(generated).to include("total_amount: number | null")
    expect(generated).to include("awaiting_allocation: boolean")
    expect(generated).to include("days_overdue: number | null")
  end

  it "条件付きで足される項目は任意項目になる" do
    expect(generated).to include("details?: unknown[]")
  end

  it "型が決まらない項目は監査ログの変更前後とバッチ詳細だけに限る" do
    unknown_lines = generated.lines.grep(/: unknown(\[\])?$/)
    expect(unknown_lines.map(&:strip)).to contain_exactly(
      "before: unknown", "after: unknown", "details?: unknown[]"
    )
  end
end
