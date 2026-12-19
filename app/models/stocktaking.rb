# frozen_string_literal: true

# 棚卸し（倉庫単位のヘッダー）。開始時点の対象倉庫の在庫を明細へ
# スナップショットし、実数を入力して差異を確認してから確定する。
# 状態は棚卸し中→確定済み／取消済み。確定前は在庫に触らず、確定時に
# 差異を在庫へ反映して在庫移動台帳にも「棚卸し」として記録する
# （実行は Inventory::Stocktaking 配下の実行クラスが担う）。
class Stocktaking < ApplicationRecord
  include AuditLoggable
  include HasLabels

  has_label :status

  STATUSES = {
    "counting" => "棚卸し中",
    "completed" => "確定済み",
    "cancelled" => "取消済み"
  }.freeze

  belongs_to :warehouse
  has_many :stocktaking_lines, -> { order(:id) }, dependent: :destroy,
           inverse_of: :stocktaking

  enum :status, STATUSES.keys.index_by(&:itself), validate: true

  # 実数の入力・確定・取消ができるか（棚卸し中だけ）。
  # 画面のボタン表示もこの判定を使う
  def editable?
    counting?
  end

  def cancellable?
    counting?
  end

  # 確定できるか（棚卸し中で、全明細に実数が入力済み）。
  # 引当済み数を下回る実数などの最終判定は確定処理側で行う
  def completable?
    return false unless counting?

    stocktaking_lines.all?(&:counted?)
  end

  def self.status_options
    STATUSES.map { |value, label| { value: value, label: label } }
  end

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[warehouse_id status].freeze

  # 棚卸し一覧の絞り込み（いずれも任意）。新しい順
  def self.filtered(warehouse_id: nil, status: nil)
    scope = includes(:warehouse, :stocktaking_lines).order(created_at: :desc, id: :desc)
    scope = scope.where(warehouse_id: warehouse_id) if warehouse_id.present?
    scope = scope.where(status: status) if status.present? && STATUSES.key?(status)
    scope
  end
end
