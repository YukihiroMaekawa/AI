# frozen_string_literal: true

# AIアシスタント画面の質問サジェスト（よく聞く質問のボタン）。
# 照会・使い方・操作提案の3系統を混ぜ、機能の入口として使う。
# 対応する画面の権限が無い質問は出さない（答えられない質問を
# 勧めないため。使い方は AIアシスタント画面の権限で足りる）。
class AiAssistant::Suggestions
  # [質問文, 対応する画面キー]
  QUESTIONS = [
    [ "在庫が少ない商品は？", "stocks" ],
    [ "遅延している注文を教えて", "orders" ],
    [ "賞味期限が近いロットは？", "stocks" ],
    [ "欠品しそうな注文はありますか？", "shortage_simulations" ],
    [ "今月の売上を販売用商品CD別に教えて", "sales_reports" ],
    [ "顧客ランクの分布を教えて", "customers" ],
    [ "返品の手順を教えて", "ai_assistant" ],
    [ "入庫から出庫までの流れを教えて", "ai_assistant" ]
  ].freeze

  def self.call(user)
    return [] unless user

    QUESTIONS.filter_map do |question, screen_key|
      question if user.can_access?(screen_key)
    end
  end
end
