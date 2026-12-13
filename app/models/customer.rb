# frozen_string_literal: true

# 顧客マスター。注文は顧客コードで必須参照し、ポイント残高は
# 注文登録時の利用・キャンセル時の返還・出荷完了時の付与で増減する。
# 残高の増減は CustomerPoints が台帳（PointTransaction）とセットで行い、
# マスター画面・APIからは直接変更できない。
class Customer < ApplicationRecord
  include LabeledOptions
  include WebhookNotifiable
  include AuditLoggable

  # 個人情報は監査ログの変更前後の値に含めない
  audit_excluded_attributes %i[name address phone email]

  # 注文フォームの選択肢では残高も分かるよう、ラベルに残高を含める
  self.options_label_method = :label_with_points

  has_many :orders, dependent: :restrict_with_error
  has_many :point_transactions, -> { order(created_at: :desc, id: :desc) },
           dependent: :restrict_with_error, inverse_of: :customer
  has_many :customer_mail_deliveries, dependent: :restrict_with_error,
           inverse_of: :customer

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validates :point_balance, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  # 削除ガード（文言はモデル側に持ち、コントローラは errors をそのまま返す）
  before_destroy :ensure_not_referenced, prepend: true

  def label
    "#{code} #{name}"
  end

  def label_with_points
    "#{label}（ポイント残高 #{point_balance}pt）"
  end

  scope :ordered, -> { order(:code) }

  # 一覧共通の絞り込みキー（ListFilters が参照する正）
  FILTER_KEYS = %i[code name].freeze

  # 顧客マスター一覧の検索（部分一致、いずれも任意）
  def self.search(code: nil, name: nil)
    scope = ordered
    scope = scope.where("code ILIKE ?", "%#{code}%") if code.present?
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  private

  def ensure_not_referenced
    errors.add(:base, "注文が存在する顧客は削除できません") if orders.exists?
    if point_transactions.exists?
      errors.add(:base, "ポイント履歴が存在する顧客は削除できません")
    end
    if customer_mail_deliveries.exists?
      errors.add(:base, "メール送信履歴が存在する顧客は削除できません")
    end
    throw(:abort) if errors[:base].any?
  end
end
