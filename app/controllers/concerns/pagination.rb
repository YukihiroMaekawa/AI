# frozen_string_literal: true

# 一覧のページング共通処理（画面・API 共通の SSoT）。
# params[:page] を見て [records, { page:, total_pages:, total_count: }] を返す。
module Pagination
  extend ActiveSupport::Concern

  private

  def paginate(scope, per_page: 20)
    total_count = scope.count
    page = [ params[:page].to_i, 1 ].max
    total_pages = [ (total_count / per_page.to_f).ceil, 1 ].max
    records = scope.offset((page - 1) * per_page).limit(per_page)
    [ records, { page: page, total_pages: total_pages, total_count: total_count } ]
  end
end
