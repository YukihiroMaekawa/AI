# frozen_string_literal: true

class HomeController < ApplicationController
  def index
    # props 一式は DashboardStats がキャッシュ経由で返す（キーの算出元が
    # 変わったときだけ集計クエリが再実行される）
    render inertia: "home/index", props: DashboardStats.cached_snapshot
  end
end
