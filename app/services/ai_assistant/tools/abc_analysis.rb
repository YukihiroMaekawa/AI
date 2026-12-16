# frozen_string_literal: true

# ABC分析（分類別の件数と上位商品、棚配置の移動提案がある商品）
class AiAssistant::Tools::AbcAnalysis < AiAssistant::Tools::Base
  def self.definition
    {
      name: "abc_analysis",
      description: "ABC分析（出荷数量の累計構成比によるA/B/C分類、分類別の件数と上位商品、" \
                   "棚配置の移動提案がある商品）",
      parameters: {
        type: "OBJECT",
        properties: {
          period_days: { type: "INTEGER", description: "集計期間（#{Reports::AbcAnalysis::PERIOD_DAYS_OPTIONS.join(' / ')} 日、" \
                         "既定#{Reports::AbcAnalysis::DEFAULT_PERIOD_DAYS}日）" }
        }
      }
    }
  end

  # analysis はテストでスタブ入力（行データ）を渡せるよう注入可能にする
  def initialize(args, analysis: nil, user: nil)
    super(args, user: user)
    @analysis = analysis
  end

  def call
    analysis = @analysis || ::Reports::AbcAnalysis.new(period_days: args["period_days"])
    rows = analysis.rows
    {
      period_days: analysis.period_days,
      classification_counts: rows.group_by(&:classification)
                                 .transform_values(&:size),
      top_products: rows.first(LIMIT).map do |row|
        {
          code: row.product_variant.sku, name: row.product_variant.product_name,
          classification: row.classification,
          net_shipped_quantity: row.net_shipped_quantity,
          cumulative_percent: row.cumulative_percent,
          suggestion: row.suggestion_label
        }
      end,
      relocation_suggestions: rows.select(&:suggestion).first(LIMIT).map do |row|
        {
          code: row.product_variant.sku, name: row.product_variant.product_name,
          classification: row.classification,
          suggestion: row.suggestion_label,
          storages: row.storages.map(&:label)
        }
      end
    }
  end
end
