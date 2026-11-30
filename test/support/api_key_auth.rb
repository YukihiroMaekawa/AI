# frozen_string_literal: true

# APIキー認証が要る統合テストの共通準備。
# 許可キーを ENV["ORDER_API_KEYS"] に差し替え（テスト後に元の値へ戻す）、
# 認証ヘッダーとレスポンス JSON のパースを提供する。
# 差し替えるキーは api_keys を上書きすれば変更できる（複数キーを使うテスト用）。
module ApiKeyAuth
  extend ActiveSupport::Concern

  API_KEY = "test-api-key"

  included do
    setup do
      @original_api_keys = ENV["ORDER_API_KEYS"]
      ENV["ORDER_API_KEYS"] = api_keys
    end

    teardown do
      if @original_api_keys.nil?
        ENV.delete("ORDER_API_KEYS")
      else
        ENV["ORDER_API_KEYS"] = @original_api_keys
      end
    end
  end

  # 差し替える許可キー（カンマ区切りで複数指定可）
  def api_keys
    API_KEY
  end

  # 既定では差し替え済みの許可キーの先頭を使う（api_keys を上書きした
  # テストでも、ヘッダーと ENV が一致するようにするため）
  def auth_headers(key = api_keys.split(",").first.strip)
    { "Authorization" => "Bearer #{key}" }
  end

  def response_json
    JSON.parse(response.body)
  end
end
