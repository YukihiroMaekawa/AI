# frozen_string_literal: true

# 使い方の質問に答えるためのマニュアル検索。docs/manual/ 配下に
# ユースケースごとに分割されたマニュアル（目次のREADME.mdを除く）の
# 章を知識源とし、キーワードに合う章の抜粋を返す。回答文の生成は
# LLM が抜粋をもとに行い、マニュアルに無い手順を推測させない。
class AiAssistant::Tools::ManualSearch < AiAssistant::Tools::Base
  MANUAL_DIR = Rails.root.join("docs/manual")
  MAX_SECTIONS = 3
  EXCERPT_LIMIT = 1_500

  # ユースケースの言い換え（質問の言葉→マニュアルの言葉）
  SYNONYMS = {
    "入庫" => %w[入庫予定 入庫確定 仕入先],
    "引当" => %w[在庫引当 引当済],
    "箱割り" => %w[箱割り 伝票],
    "検品" => %w[検品 QR],
    "出庫" => %w[出庫 出荷],
    "返品" => %w[返品 在庫戻し],
    "ポイント" => %w[ポイント ランク 還元率],
    "クーポン" => %w[クーポン],
    "売上" => %w[売上管理 売上計上]
  }.freeze

  def self.definition
    {
      name: "manual_search",
      description: "システムの使い方（各画面・業務フローの手順）をマニュアルから検索する。" \
                   "「返品はどうやるの？」「入庫の手順は？」のような使い方の質問で必ず使う",
      parameters: {
        type: "OBJECT",
        properties: {
          query: { type: "STRING", description: "使い方を知りたい機能・業務のキーワード" }
        }
      }
    }
  end

  def call
    query = args["query"].to_s.strip
    return { error: "検索キーワードを指定してください" } if query.empty?
    return { error: "マニュアルが見つかりません" } if manual_paths.empty?

    sections = ranked_sections(query).first(MAX_SECTIONS)
    return { query: query, sections: [], note: "マニュアルに該当する章がありませんでした" } if sections.empty?

    { query: query, sections: sections }
  end

  private

  def ranked_sections(query)
    terms = search_terms(query)
    manual_sections.filter_map do |title, body|
      score = terms.sum { |term| body.scan(term).size + (title.include?(term) ? 5 : 0) }
      next if score.zero?

      [ score, { title: title, excerpt: body.strip.truncate(EXCERPT_LIMIT) } ]
    end.sort_by { |score, _section| -score }.map(&:last)
  end

  def search_terms(query)
    terms = query.split(/[\s　、。（）「」？?]+/).reject { |term| term.length < 2 }
    expanded = terms.flat_map { |term| SYNONYMS.fetch(term, []) }
    (terms + expanded).uniq
  end

  def manual_paths
    Dir.glob(MANUAL_DIR.join("*.md")).reject { |path| File.basename(path) == "README.md" }.sort
  end

  # 「## 章タイトル」ごとに分割する（章番号つきタイトルをそのまま返す）
  def manual_sections
    manual_paths.flat_map do |path|
      File.read(path).split(/^## /).drop(1).filter_map do |chunk|
        title, _sep, body = chunk.partition("\n")
        [ title.strip, body ] unless title.strip.empty?
      end
    end
  end
end
