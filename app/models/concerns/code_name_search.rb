# frozen_string_literal: true

# コード・名前で絞り込むマスター一覧検索の共通骨格。
# 対象モデルは ordered スコープを持ち、一覧共通の絞り込みキー
# （FILTER_KEYS、ListFilters が参照する正）はここで一本化する。
module CodeNameSearch
  extend ActiveSupport::Concern

  FILTER_KEYS = %i[code name].freeze

  included do
    const_set(:FILTER_KEYS, CodeNameSearch::FILTER_KEYS)
  end

  class_methods do
    # 一覧の検索（コード・名前とも部分一致、いずれも任意）
    def search(code: nil, name: nil)
      scope = ordered
      scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
      scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
      scope
    end
  end
end
