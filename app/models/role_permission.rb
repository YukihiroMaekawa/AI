# frozen_string_literal: true

# カスタムロールの画面アクセス権（1行＝1画面アクセス可）。
# admin ロールは全画面アクセス可のため権限行を持たない。
class RolePermission < ApplicationRecord
  include AuditLoggable

  belongs_to :role

  validates :screen_key, presence: true, inclusion: { in: ScreenCatalog.keys },
                         uniqueness: { scope: :role_id }
  validate :admin_role_has_no_permissions

  def screen_label
    ScreenCatalog.label_for(screen_key)
  end

  private

  def admin_role_has_no_permissions
    return unless role&.admin?

    errors.add(:base, "管理者ロールには画面権限を設定できません（全画面アクセス可です）")
  end
end
