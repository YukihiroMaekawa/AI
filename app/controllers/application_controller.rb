class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  private

  # バリデーションエラー付きでフォーム画面へ戻す共通処理
  def redirect_with_errors(path, record)
    redirect_to path, inertia: { errors: record.errors.to_hash(true) }
  end

  # 一覧画面のページネーション共通処理。
  # params[:page] を見て [records, pagination_hash] を返す。
  def paginate(scope, per_page: 20)
    total_count = scope.count
    page = [ params[:page].to_i, 1 ].max
    total_pages = [ (total_count / per_page.to_f).ceil, 1 ].max
    records = scope.offset((page - 1) * per_page).limit(per_page)
    [ records, { page: page, total_pages: total_pages, total_count: total_count } ]
  end
end
