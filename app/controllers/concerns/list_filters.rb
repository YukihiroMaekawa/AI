# frozen_string_literal: true

# 一覧の絞り込みパラメータの取り出し共通処理（SSoT）。
# 絞り込みキーの正はモデル側の FILTER_KEYS で、一覧・CSVエクスポート・
# filters props はすべてここを通す。キーを追加するときは FILTER_KEYS と
# モデルの filtered / search だけを直せばよく、入口ごとの複製で
# 画面とCSVの対象が食い違うことがない。
module ListFilters
  extend ActiveSupport::Concern

  private

  # モデルの FILTER_KEYS 順に params から取り出し、未指定は "" にする
  # （filters props の初期値と、filtered / search の任意引数を兼ねる）
  def filter_params_for(model)
    model::FILTER_KEYS.index_with { |key| params[key] || "" }
  end
end
