# frozen_string_literal: true

module Api
  module V1
    # 外部連携APIの共通基盤。
    # 画面側の ApplicationController（セッション・CSRF・ブラウザ判定）は使わず、
    # APIキー（Bearer トークン）認証だけを行う。
    class BaseController < ActionController::API
      # 一覧のページングは画面側と共通の Pagination concern を使う
      include Pagination

      before_action :authenticate_api_key!

      private

      # 検証エラーの共通レスポンス
      def render_unprocessable(errors)
        render json: { errors: errors }, status: :unprocessable_entity
      end

      # 競合（業務ガード抵触など）の共通レスポンス
      def render_conflict_errors(errors)
        render json: { errors: errors }, status: :conflict
      end

      # モデルの検証エラーを「項目: メッセージ」の形に整える（:base はそのまま）
      def model_errors(record)
        record.errors.map do |error|
          error.attribute == :base ? error.message : "#{error.attribute}: #{error.message}"
        end
      end

      # 一覧のページング（Pagination#paginate の別名。規則は画面側と共通）
      def paginate_scope(scope, per_page: 20)
        paginate(scope, per_page: per_page)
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
