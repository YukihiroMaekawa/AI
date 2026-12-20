# frozen_string_literal: true

# Gemini に渡す問い合わせ文から、既知の顧客情報と一般的な個人情報表記を除く。
class Reports::InquiryTextAnonymizer
  EMAIL_PATTERN = /\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b/i
  PHONE_PATTERN = /(?<!\d)(?:\+?81[\s(-]?)?0\d{1,4}[\s)-]?\d{1,4}[\s-]?\d{3,4}(?!\d)/
  POSTAL_CODE_PATTERN = /〒?\s{0,8}\d{3}-?\d{4}/
  ADDRESS_PATTERN =
    /(?:北海道|東京都|京都府|大阪府|(?:青森|岩手|宮城|秋田|山形|福島|茨城|栃木|群馬|埼玉|千葉|神奈川|新潟|富山|石川|福井|山梨|長野|岐阜|静岡|愛知|三重|滋賀|兵庫|奈良|和歌山|鳥取|島根|岡山|広島|山口|徳島|香川|愛媛|高知|福岡|佐賀|長崎|熊本|大分|宮崎|鹿児島|沖縄)県)[\p{Han}\p{Hiragana}\p{Katakana}0-9０-９ー－-]+/
  MUNICIPAL_ADDRESS_PATTERN =
    /[\p{Han}]{1,8}(?:市|区|町|村)[\p{Han}]{0,10}\d{1,4}(?:[-－丁目番地号]\d{1,4})*/
  URL_PATTERN = %r{https?://\S+}i
  NAMED_PII_PATTERN = /(?:住所|氏名|電話番号|連絡先|メールアドレス)\s*[:：]?\s*[^\s、。]+/
  HONORIFIC_NAME_PATTERN = /[\p{L}]{1,20}(?:さん|さま|様|氏|くん|ちゃん)/
  CONTEXTUAL_NAME_PATTERN =
    /(?:担当者|担当|お名前|氏名|宛名|ご本人)\s*(?:(?:は|が)\s*[\p{L}][\p{L}\d._'’\-ー・]{0,19}(?:\s+[\p{L}][\p{L}\d._'’\-ー・]{0,19})?(?=さん|さま|様|氏|です|と申します)|[:：]\s*[\p{L}][\p{L}\d._'’\-ー・]{0,19}(?:\s+[\p{L}][\p{L}\d._'’\-ー・]{0,19})?(?=$|[\s、。,，.!！?？]))/
  INTRODUCED_NAME_PATTERN =
    /(?:私|わたし|僕|当方)(?:は|が)?\s*[\p{L}]{1,20}(?:\s+[\p{L}]{1,20})?(?:です|と申します)|[\p{L}]{1,20}(?:\s+[\p{L}]{1,20})?と申します/

  def self.call(text:, sensitive_values: [])
    new(text:, sensitive_values:).call
  end

  def initialize(text:, sensitive_values: [])
    @text = text.to_s
    @sensitive_values = sensitive_values
  end

  def call
    text = @text.unicode_normalize(:nfkc)
    @sensitive_values.compact_blank.each do |value|
      normalized_value = value.to_s.unicode_normalize(:nfkc)
      next if normalized_value.blank?

      text = replace_sensitive_value(text, normalized_value)
    end
    text.gsub!(EMAIL_PATTERN, "[メールアドレス]")
    text.gsub!(PHONE_PATTERN, "[電話番号]")
    text.gsub!(POSTAL_CODE_PATTERN, "[郵便番号]")
    text.gsub!(ADDRESS_PATTERN, "[住所]")
    text.gsub!(MUNICIPAL_ADDRESS_PATTERN, "[住所]")
    text.gsub!(URL_PATTERN, "[URL]")
    text.gsub!(NAMED_PII_PATTERN, "[個人情報]")
    text.gsub!(HONORIFIC_NAME_PATTERN, "[氏名]")
    text.gsub!(CONTEXTUAL_NAME_PATTERN, "[氏名]")
    text.gsub!(INTRODUCED_NAME_PATTERN, "[氏名]")
    text.squish
  end

  private

  def replace_sensitive_value(text, value)
    characters = text.each_char.to_a
    lowered_characters = []
    original_indexes = []
    characters.each_with_index do |character, index|
      lowered = character.downcase.each_char.to_a
      lowered_characters.concat(lowered)
      original_indexes.concat(Array.new(lowered.length, index))
    end
    lowered_value = value.downcase
    return text if lowered_value.empty?

    lowered_text = lowered_characters.join
    matches = []
    search_offset = 0
    while (match_index = lowered_text.index(lowered_value, search_offset))
      first_index = original_indexes[match_index]
      last_index = original_indexes[match_index + lowered_value.length - 1]
      matches << [ first_index, last_index ]
      search_offset = match_index + lowered_value.length
    end
    matches.reverse_each { |first, last| characters[first..last] = "[個人情報]".chars }
    characters.join
  end
end
