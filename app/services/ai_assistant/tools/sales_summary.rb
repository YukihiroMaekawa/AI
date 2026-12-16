# frozen_string_literal: true

# 売上集計（出荷完了時に計上した売上の期間合計と内訳。返品分は差し引き済み）
class AiAssistant::Tools::SalesSummary < AiAssistant::Tools::Base
  def self.definition
    {
      name: "sales_summary",
      description: "売上集計（注文の出荷完了時に計上した売上の期間合計と、" \
                   "期間別・販売用商品CD別・顧客別の内訳。返品分はマイナス計上で差し引き済み。" \
                   "金額は円）",
      parameters: {
        type: "OBJECT",
        properties: {
          from: { type: "STRING", description: "集計開始日（YYYY-MM-DD、既定は当月1日）" },
          to: { type: "STRING", description: "集計終了日（YYYY-MM-DD、既定は今日）" },
          group_by: { type: "STRING",
                      description: "内訳の集計軸（period=期間別, product=販売用商品CD別, " \
                                   "customer=顧客別。既定は product）" },
          granularity: { type: "STRING",
                         description: "期間別の粒度（day=日別, month=月別。既定は day）" }
        }
      }
    }
  end

  # report はテストでスタブ入力（行データ）を渡せるよう注入可能にする
  def initialize(args, report: nil, user: nil)
    super(args, user: user)
    @report = report
  end

  def call
    error = invalid_grouping_error
    return error if error

    report = @report || Sales::SalesReport.new(from: args["from"], to: args["to"],
                                        group_by: args["group_by"].presence || "product",
                                        granularity: args["granularity"])
    rows = report.rows.first(LIMIT).map { |row| row_summary(row) }
    {
      from: report.from.iso8601,
      to: report.to.iso8601,
      group_by: report.group_by,
      granularity: report.granularity,
      total: row_summary(report.total),
      rows: rows,
      unpriced_line_count: report.unpriced_line_count,
      chart: chart(rows),
      table: table(rows)
    }
  end

  private

  # 集計軸・粒度の検証。不正な値は黙って既定に寄せず error を返し、
  # LLM が指定し直せるようにする（ステータス検証と同じ方式）
  def invalid_grouping_error
    group_by = args["group_by"]
    if group_by.present? && !Sales::SalesReport::GROUPINGS.key?(group_by)
      return { error: "不正な集計軸です: #{group_by}（指定できる値: " \
                      "#{Sales::SalesReport::GROUPINGS.keys.join(', ')}）" }
    end

    granularity = args["granularity"]
    if granularity.present? && !Sales::SalesReport::GRANULARITIES.key?(granularity)
      return { error: "不正な粒度です: #{granularity}（指定できる値: " \
                      "#{Sales::SalesReport::GRANULARITIES.keys.join(', ')}）" }
    end

    nil
  end

  # 回答画面にグラフ・表で表示するための添付（Responder が拾って保存する）
  def chart(rows)
    return nil if rows.empty?

    { type: "bar", title: "売上（税込）", unit: "円",
      labels: rows.map { |row| row[:label] },
      values: rows.map { |row| row[:amount_including_tax] } }
  end

  def table(rows)
    return nil if rows.empty?

    { title: "売上内訳",
      columns: %w[区分 数量 税抜 税額 税込],
      rows: rows.map do |row|
        [ row[:label], row[:quantity], row[:amount_excluding_tax],
          row[:tax_amount], row[:amount_including_tax] ]
      end }
  end

  def row_summary(row)
    {
      label: row.label,
      sub_label: row.sub_label,
      quantity: row.quantity,
      sale_amount_including_tax: row.sale_amount_including_tax,
      return_amount_including_tax: row.return_amount_including_tax,
      amount_excluding_tax: row.amount_excluding_tax,
      tax_amount: row.tax_amount,
      amount_including_tax: row.amount_including_tax
    }
  end
end
