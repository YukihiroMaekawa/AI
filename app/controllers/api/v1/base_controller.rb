# frozen_string_literal: true

module Api
  module V1
    # 外部連携APIの共通基盤。
    # 画面側の ApplicationController（セッション・CSRF・ブラウザ判定）は使わず、
    # APIキー（Bearer トークン）認証だけを行う。
    class BaseController < ActionController::API
      # 一覧のページングは画面側と共通の Pagination concern を使う
      include Pagination

      # 全リクエストの監査ログ記録（AuditLogging concern、経路は API）
      include AuditLogging

      before_action :authenticate_api_key!
      before_action :enforce_api_rate_limit!

      private

      # 監査ログの経路は API とする（AuditLogging の既定は画面）
      def audit_channel
        "api"
      end

      # 検証エラーの共通レスポンス
      def render_unprocessable(errors)
        render json: { errors: errors }, status: :unprocessable_entity
      end

      # 競合（業務ガード抵触など）の共通レスポンス
      def render_conflict_errors(errors)
        render json: { errors: errors }, status: :conflict
      end

      # 対象が見つからない場合の共通レスポンス
      def render_not_found(message)
        render json: { errors: [ message ] }, status: :not_found
      end

      # コードで対象を探し、見つからなければ 404 を描画して nil を返す。
      # 例: find_by_code_or_render(Customer, "顧客") → 「顧客コード X の顧客が見つかりません」
      def find_by_code_or_render(scope, name)
        record = scope.find_by(code: params[:code])
        render_not_found("#{name}コード #{params[:code]} の#{name}が見つかりません") unless record
        record
      end

      # 階層形APIの親倉庫を warehouse_code パラメータから解決する
      def set_parent_warehouse
        @warehouse = Warehouse.find_by(code: params[:warehouse_code])
        return if @warehouse

        render_not_found("倉庫コード #{params[:warehouse_code]} の倉庫が見つかりません")
      end

      # 階層形APIの親ロケーションを、親倉庫の配下からコードで解決する。
      # 親倉庫の配下から探すため、別倉庫のロケーションは 404 になる。
      # コードのパラメータ名は入口ごとに異なる（:code / :location_code）ため引数で受ける。
      def set_parent_location(code_param)
        @location = @warehouse.locations.find_by(code: params[code_param])
        return if @location

        render_not_found("ロケーションコード #{params[code_param]} のロケーションが見つかりません")
      end

      # 入庫予定番号から入庫予定（仕入先・倉庫・明細・SKU・棚つき）を解決する。
      # パラメータ名は入口ごとに異なる（:schedule_number / :inbound_schedule_schedule_number）
      # ため引数で受ける。
      def set_inbound_schedule_by_number(number_param)
        @schedule = InboundSchedule
                    .includes(:supplier, :warehouse,
                              inbound_schedule_lines: [ { product_variant: :product }, { shelf: :location } ])
                    .find_by(schedule_number: params[number_param])
        return if @schedule

        render_not_found("入庫予定番号 #{params[number_param]} の入庫予定が見つかりません")
      end

      # 注文番号から注文（明細・販売用商品CDつき）を解決する。
      # パラメータ名は入口ごとに異なる（:order_number / :order_order_number）ため引数で受ける。
      def set_order_by_number(number_param)
        @order = Order.includes(:customer, order_lines: { product_variant: :product })
                      .find_by(order_number: params[number_param])
        return if @order

        render_not_found("注文番号 #{params[number_param]} の注文が見つかりません")
      end

      # 必須のマスターコード（倉庫・仕入先・顧客など）をコードで解決する。
      # 実体は MasterCodeResolver（商品APIの属性解決と共用する）。
      def resolve_master_by_code(model, code, param_key:, label:)
        MasterCodeResolver.call(model, code, param_key: param_key, label: label)
      end

      # モデルの検証エラーを「項目: メッセージ」の形に整える（:base はそのまま）
      def model_errors(record)
        record.errors.map do |error|
          error.attribute == :base ? error.message : "#{error.attribute}: #{error.message}"
        end
      end

      def authenticate_api_key!
        return if api_key_valid?

        render json: { errors: [ "認証に失敗しました" ] }, status: :unauthorized
      end

      # レート制限（APIキーごとに1分あたりの上限。詳細は ApiRateLimiter）。
      # 認証の後段で数えるため、未認証リクエスト（401）は制限の対象外。
      # Redis 障害時は ApiRateLimiter が fail-open で通す
      def enforce_api_rate_limit!
        result = ApiRateLimiter.check(bearer_token)
        return if result.allowed?

        headers["Retry-After"] = result.retry_after.to_s if result.retry_after
        render json: { errors: [ "リクエスト数の上限を超えました。しばらく待ってから再試行してください" ] },
               status: :too_many_requests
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
