# frozen_string_literal: true

module Api
  module V1
    # 外部連携APIの共通基盤。
    # 画面側の ApplicationController（セッション・CSRF・ブラウザ判定）は使わず、
    # APIキー（Bearer トークン）認証だけを行う。
    class BaseController < ActionController::API
      before_action :authenticate_api_key!

      private

      # 検証エラーの共通レスポンス
      def render_unprocessable(errors)
        render json: { errors: errors }, status: :unprocessable_entity
      end

      # モデルの検証エラーを「項目: メッセージ」の形に整える（:base はそのまま）
      def model_errors(record)
        record.errors.map do |error|
          error.attribute == :base ? error.message : "#{error.attribute}: #{error.message}"
        end
      end

      # 一覧のページング（画面側 ApplicationController#paginate と同じ規則: 20件/ページ）。
      # [records, { page:, total_pages:, total_count: }] を返す。
      def paginate_scope(scope, per_page: 20)
        total_count = scope.count
        page = [ params[:page].to_i, 1 ].max
        total_pages = [ (total_count / per_page.to_f).ceil, 1 ].max
        records = scope.offset((page - 1) * per_page).limit(per_page)
        [ records, { page: page, total_pages: total_pages, total_count: total_count } ]
      end

      def authenticate_api_key!
        return if api_key_valid?

        render json: { errors: [ "認証に失敗しました" ] }, status: :unauthorized
      end

      # 許可キーは環境変数 ORDER_API_KEYS（カンマ区切り）から読む。
      # 未設定・空の場合は全リクエストを拒否する（fail-closed）。
      # 比較は SHA256 ダイジェスト同士の定数時間比較で行い、
      # キー長や一致位置の情報がタイミングから漏れないようにする。
      def api_key_valid?
        keys = configured_api_keys
        return false if keys.empty?

        token = bearer_token
        return false if token.blank?

        presented = Digest::SHA256.hexdigest(token)
        keys.any? do |key|
          ActiveSupport::SecurityUtils.secure_compare(presented, Digest::SHA256.hexdigest(key))
        end
      end

      def configured_api_keys
        ENV.fetch("ORDER_API_KEYS", "").split(",").map(&:strip).reject(&:empty?)
      end

      def bearer_token
        header = request.headers["Authorization"].to_s
        header[/\ABearer\s+(.+)\z/i, 1]&.strip
      end
    end
  end
end
