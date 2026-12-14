# frozen_string_literal: true

# 一覧のページング共通処理（画面・API 共通の SSoT）。
# params[:page] を見て [records, { page:, total_pages:, total_count: }] を返す。
# レポートのように集計済みの配列を渡す場合は paginate_array を使う
# （CSV 出力など全件が必要な経路はページングしない）。
module Pagination
  extend ActiveSupport::Concern

  private

  def paginate(scope, per_page: 20)
    # 件数集計を select する一覧（locations.* , COUNT(...) AS ...）では
    # そのまま count すると SQL が壊れるため、表示用の select / order /
    # includes を外して数える。group 付きでは count がグループごとの
    # ハッシュになるため、その件数を総件数とする
    count = scope.except(:select, :order, :includes, :limit, :offset).count
    total_count = count.is_a?(Hash) ? count.size : count
    records = scope.offset((current_page - 1) * per_page).limit(per_page)
    [ records, pagination_info(total_count, per_page) ]
  end

  def paginate_array(rows, per_page: 20)
    page_rows = rows.slice((current_page - 1) * per_page, per_page) || []
    [ page_rows, pagination_info(rows.size, per_page) ]
  end

  def current_page
    [ params[:page].to_i, 1 ].max
  end

  def pagination_info(total_count, per_page)
    { page: current_page,
      total_pages: [ (total_count / per_page.to_f).ceil, 1 ].max,
      total_count: total_count }
  end
end
