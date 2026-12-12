# frozen_string_literal: true

# 廃棄理由マスター。在庫の廃棄時に選択する。
# 「期限切れ」理由は名称ではなくコード（expired）で判定する
# （名称を変更しても廃棄ルールが変わらないようにするため）。
class DisposalReason < ApplicationRecord
  include LabeledOptions
  include AuditLoggable

  EXPIRED_CODE = "expired"

  has_many :stock_disposals, dependent: :restrict_with_error

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_no_stock_disposals, prepend: true

  def label
    "#{code} #{name}"
  end

  # 期限切れ理由かどうか（廃棄上限の判定に使う）
  def expired?
    code == EXPIRED_CODE
  end

  scope :ordered, -> { order(:code) }

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[code name].freeze

  # 廃棄理由マスター一覧の検索（部分一致、いずれも任意）
  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  private

  def ensure_no_stock_disposals
    return unless stock_disposals.exists?

    errors.add(:base, "廃棄履歴が存在する廃棄理由は削除できません")
    throw(:abort)
  end
end
