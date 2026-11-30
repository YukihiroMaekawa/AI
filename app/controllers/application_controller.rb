class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # 一覧のページネーション共通処理（Pagination concern）
  include Pagination

  private

  # バリデーションエラー付きでフォーム画面へ戻す共通処理
  def redirect_with_errors(path, record)
    redirect_to path, inertia: { errors: record.errors.to_hash(true) }
  end
end
