# frozen_string_literal: true

# ユーザーロール。admin（管理者）は全画面アクセス可で編集・削除不可。
# カスタムロールは画面ごとのアクセス可否（role_permissions）で判定する。
# 権限行が無い画面はアクセス不可（fail-closed）。
class Role < ApplicationRecord
  include AuditLoggable

  ADMIN_NAME = "管理者"

  has_many :users, dependent: :restrict_with_error
  has_many :role_permissions, dependent: :destroy

  validates :name, presence: true, uniqueness: true
  validate :only_one_admin_role, if: :admin?

  before_update :ensure_admin_immutable, if: -> { admin_was }
  before_destroy :ensure_admin_not_destroyed, prepend: true

  scope :ordered, -> { order(admin: :desc, id: :asc) }

  FILTER_KEYS = %i[name].freeze

  def self.search(name: nil)
    scope = ordered
    scope = scope.where("name ILIKE ?", "%#{name}%") if name.present?
    scope
  end

  # admin ロール（無ければ作る。シードと初期セットアップの入口）
  def self.admin_role
    find_or_create_by!(admin: true) { |role| role.name = ADMIN_NAME }
  end

  def reload(...)
    @screen_keys = nil
    super
  end

  def editable?
    !admin?
  end

  # アクセスできる画面キー一覧。admin は全画面（権限行は持たない）
  def screen_keys
    return ScreenCatalog.keys if admin?

    @screen_keys ||= role_permissions.pluck(:screen_key)
  end

  def can_access?(screen_key)
    screen_keys.include?(screen_key)
  end

  # カスタムロールの画面権限を置き換える（不正なキーは捨てる）。
  # admin は編集不可のため何もしない。
  def replace_screen_keys!(keys)
    return if admin?

    @screen_keys = nil
    desired = Array(keys).map(&:to_s).select { |key| ScreenCatalog.key?(key) }.uniq
    transaction do
      role_permissions.where.not(screen_key: desired).destroy_all
      (desired - role_permissions.pluck(:screen_key)).each do |key|
        role_permissions.create!(screen_key: key)
      end
    end
  end

  private

  def only_one_admin_role
    return unless Role.where(admin: true).where.not(id: id).exists?

    errors.add(:admin, "管理者ロールは1つだけです")
  end

  def ensure_admin_immutable
    errors.add(:base, "管理者ロールは編集できません")
    throw(:abort)
  end

  def ensure_admin_not_destroyed
    return unless admin?

    errors.add(:base, "管理者ロールは削除できません")
    throw(:abort)
  end
end
