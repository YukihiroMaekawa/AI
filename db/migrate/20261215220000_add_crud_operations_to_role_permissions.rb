# frozen_string_literal: true

# 画面権限を「アクセス可否」から操作別（参照・追加・編集・削除）へ拡張する。
# 既存の権限行は従来どおり全操作可として移行する。
# 参照が無いのに追加・編集・削除だけ付く状態は check 制約で禁止する。
class AddCrudOperationsToRolePermissions < ActiveRecord::Migration[8.1]
  def change
    add_column :role_permissions, :can_read, :boolean, null: false, default: true
    add_column :role_permissions, :can_create, :boolean, null: false, default: true
    add_column :role_permissions, :can_update, :boolean, null: false, default: true
    add_column :role_permissions, :can_destroy, :boolean, null: false, default: true

    add_check_constraint :role_permissions,
                         "can_read OR (NOT can_create AND NOT can_update AND NOT can_destroy)",
                         name: "role_permissions_read_required_for_operations"
  end
end
