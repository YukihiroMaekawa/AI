# frozen_string_literal: true

# カスタムロールの画面権限（1行＝1画面の操作別権限）。
# 参照・追加・編集・削除を画面ごとに持ち、参照が無ければ
# 追加・編集・削除は付けられない（検証とDB check制約の両方で担保）。
# admin ロールは全画面・全操作可のため権限行を持たない。
class RolePermission < ApplicationRecord
  include AuditLoggable

  belongs_to :role

  validates :screen_key, presence: true, inclusion: { in: ScreenCatalog.keys },
                         uniqueness: { scope: :role_id }
  validate :admin_role_has_no_permissions
  validate :read_required_for_operations

  # 操作キー → 可否（画面表示・判定の共通形）
  def operations
    ScreenCatalog.operation_keys.to_h { |key| [ key, public_send("can_#{key}") ] }
  end

  def allowed?(operation)
    operations[operation.to_s] == true
  end

  def screen_label
    ScreenCatalog.label_for(screen_key)
  end

  private

  def admin_role_has_no_permissions
    return unless role&.admin?

    errors.add(:base, "管理者ロールには画面権限を設定できません（全画面アクセス可です）")
  end

  def read_required_for_operations
    return if can_read
    return unless can_create || can_update || can_destroy

    errors.add(:base, "参照権限が無い画面には追加・編集・削除権限を付けられません")
  end
end
