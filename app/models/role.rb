# frozen_string_literal: true

# ユーザーロール。admin（管理者）は全画面・全操作可で編集・削除不可。
# カスタムロールは画面ごとの操作別権限（role_permissions:
# 参照・追加・編集・削除）で判定する。参照が前提で、権限行が無い画面は
# 全操作不可（fail-closed）。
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
    @permissions = nil
    super
  end

  def editable?
    !admin?
  end

  # 画面キー → 操作キー → 可否。admin は全画面・全操作可（権限行は持たない）。
  # 権限行が無い画面は含めない（全操作不可）。
  def permissions
    return full_permissions if admin?

    @permissions ||= role_permissions.to_h { |permission| [ permission.screen_key, permission.operations ] }
  end

  # 参照できる画面キー一覧（サイドバーメニューの表示対象）
  def screen_keys
    permissions.select { |_key, operations| operations["read"] }.keys
  end

  def can_access?(screen_key)
    can?(screen_key, "read")
  end

  def can?(screen_key, operation)
    permissions.dig(screen_key, operation.to_s) == true
  end

  # カスタムロールの画面権限を置き換える。
  # permissions は画面キー → 操作キー配列（または操作キー → 真偽値）。
  # 不正な画面・操作キーは捨て、参照が無い画面は行ごと持たない
  # （参照なしに追加・編集・削除だけは付けられない）。
  # admin は編集不可のため何もしない。
  def replace_permissions!(permissions)
    return if admin?

    @permissions = nil
    desired = normalize_permissions(permissions)
    transaction do
      role_permissions.where.not(screen_key: desired.keys).destroy_all
      desired.each do |screen_key, operations|
        permission = role_permissions.find_or_initialize_by(screen_key: screen_key)
        permission.assign_attributes(
          ScreenCatalog.operation_keys.to_h { |key| [ "can_#{key}", operations.include?(key) ] }
        )
        permission.save!
      end
    end
    # 置き換え前の関連キャッシュと判定キャッシュを捨てる
    role_permissions.reset
    @permissions = nil
  end

  private

  def full_permissions
    ScreenCatalog.keys.to_h do |screen_key|
      [ screen_key, ScreenCatalog.operation_keys.to_h { |key| [ key, true ] } ]
    end
  end

  # 画面キー → 有効な操作キー配列へ正規化する（参照なしの画面は落とす）
  def normalize_permissions(permissions)
    return {} unless permissions.respond_to?(:each_pair)

    permissions.each_pair.with_object({}) do |(screen_key, operations), desired|
      key = screen_key.to_s
      next unless ScreenCatalog.key?(key)

      granted = granted_operations(operations)
      desired[key] = granted if granted.include?("read")
    end
  end

  def granted_operations(operations)
    keys = if operations.respond_to?(:each_pair)
             operations.each_pair.select { |_key, value| truthy?(value) }.map { |key, _value| key.to_s }
    else
             Array(operations).map(&:to_s)
    end
    keys & ScreenCatalog.operation_keys
  end

  def truthy?(value)
    value == true || %w[true 1].include?(value.to_s)
  end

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
