# frozen_string_literal: true

module Api
  module V1
    # マスターコード（倉庫・仕入先・顧客・商品企画など）をコードで解決する。
    # 戻り値は [レコード, エラー文字列の配列]。コードは前後空白を除いて
    # 探し、エラー文言にも除去後のコードを表示する（入口ごとに揃える）。
    # 任意項目（商品APIの既定仕入先など）は呼び出し側で未指定・空を
    # 先に処理し、コードがある場合だけここへ渡す。
    class MasterCodeResolver
      def self.call(model, code, param_key:, label:)
        code = code.to_s.strip
        return [ nil, [ "#{param_key}: #{label}を指定してください" ] ] if code.blank?

        record = model.find_by(code: code)
        return [ nil, [ "#{param_key}: #{label}「#{code}」が存在しません" ] ] unless record

        [ record, [] ]
      end
    end
  end
end
