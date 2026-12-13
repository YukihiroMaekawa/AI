# frozen_string_literal: true

# AIアシスタント画面の質問サジェスト（よく聞く質問のボタン）。
# 照会・使い方・操作提案の3系統を混ぜ、機能の入口として使う。
class AiAssistant::Suggestions
  QUESTIONS = [
    "在庫が少ない商品は？",
    "遅延している注文を教えて",
    "賞味期限が近いロットは？",
    "欠品しそうな注文はありますか？",
    "今月の売上を商品別に教えて",
    "顧客ランクの分布を教えて",
    "返品の手順を教えて",
    "入庫から出庫までの流れを教えて"
  ].freeze

  def self.call
    QUESTIONS
  end
end
