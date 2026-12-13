# frozen_string_literal: true

# ログイン（ユーザー）とロール権限（画面ごとのアクセス可否）の基盤。
# admin ロールは全画面アクセス可で編集不可（権限行を持たず、判定で常に許可）。
# カスタムロールは role_permissions の行がある画面だけアクセスできる。
# 監査ログには操作ユーザーを残す（ユーザー削除後も読めるようラベルを写す）。
class CreateUsersAndRoles < ActiveRecord::Migration[8.1]
  def change
    create_table :roles do |t|
      t.string :name, null: false
      t.boolean :admin, null: false, default: false

      t.timestamps
    end
    add_index :roles, :name, unique: true
    # admin ロールは1つだけ（部分一意インデックスで担保）
    add_index :roles, :admin, unique: true, where: "admin", name: "index_roles_on_admin_unique"

    create_table :users do |t|
      t.string :login_id, null: false
      t.string :name, null: false
      t.string :password_digest, null: false
      t.references :role, null: false, foreign_key: true
      t.boolean :active, null: false, default: true

      t.timestamps
    end
    add_index :users, :login_id, unique: true

    create_table :role_permissions do |t|
      t.references :role, null: false, foreign_key: true
      t.string :screen_key, null: false

      t.timestamps
    end
    add_index :role_permissions, %i[role_id screen_key], unique: true

    add_column :audit_logs, :user_id, :bigint
    add_column :audit_logs, :user_label, :string
    add_index :audit_logs, :user_id
  end
end
