# frozen_string_literal: true

# 配送業者の追跡ページへのリンク生成ルール（SSOT）。
# 追跡番号には伝票番号（箱ごとの slip_number）を使い、各社の公式の
# 問い合わせURLに伝票番号を渡して、番号入力済みのページへリンクする。
# URL形式が確認できていない業者・番号が空の場合はリンクを作らない（nil）。
#
# 各社のURL形式の確認根拠（2026-12-01 に実URLで確認）:
# - ヤマト運輸: 荷物お問い合わせシステムは POST 専用のため、GET で番号を
#   渡せる公式の事前通知・荷物状況問い合わせページを使う（番号が入力済みで開く）
# - 佐川急便: お荷物問い合わせサービスの検索URL（okurijoNo）
# - 日本郵便: 個別番号検索の直接検索URL（reqCodeNo1）。検索結果ページが返る
# - 西濃運輸: お届け状況確認の検索URL（GNPNO1）。検索結果ページが返る
module Shipping::CarrierTracking
  URL_TEMPLATES = {
    "yamato" => "https://jizen.kuronekoyamato.co.jp/jizen/servlet/crjz.b.NQ0010?id=%s",
    "sagawa" => "https://k2k.sagawa-exp.co.jp/p/web/okurijosearch.do?okurijoNo=%s",
    "japan_post" => "https://trackings.post.japanpost.jp/services/srv/search/direct?reqCodeNo1=%s",
    "seino" => "https://track.seino.co.jp/cgi-bin/gnpquery.pgm?GNPNO1=%s"
  }.freeze

  def self.url_for(carrier, tracking_number)
    template = URL_TEMPLATES[carrier]
    return nil if template.nil? || tracking_number.blank?

    format(template, ERB::Util.url_encode(tracking_number.to_s))
  end
end
