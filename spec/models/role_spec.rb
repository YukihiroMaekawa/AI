# frozen_string_literal: true

require "rails_helper"

RSpec.describe Role do
  # db:seed 済みの管理者が残っているDBでも前提が崩れないよう空にする
  before do
    User.delete_all
    RolePermission.delete_all
    Role.delete_all
  end

  it "admin role can access every screen and operation and is not editable" do
    role = described_class.admin_role
    expect(role.admin?).to be(true)
    expect(role.editable?).to be(false)
    expect(role.screen_keys).to eq(ScreenCatalog.keys)
    expect(role.can_access?("roles")).to be(true)
    ScreenCatalog.operation_keys.each do |operation|
      expect(role.can?("roles", operation)).to be(true)
    end
    expect(role.role_permissions).to be_empty
  end

  it "admin role cannot be renamed or destroyed, and there is only one" do
    role = described_class.admin_role
    expect(role.update(name: "変更")).to be(false)
    expect(role.destroy).to be(false)
    expect(described_class.new(name: "別管理者", admin: true)).not_to be_valid
  end

  it "custom role permissions can be replaced per operation, ignoring unknown keys" do
    role = described_class.create!(name: "出荷担当")
    role.replace_permissions!("orders" => %w[read create unknown_operation],
                              "shipments" => %w[read],
                              "unknown_screen" => %w[read])
    expect(role.screen_keys).to contain_exactly("orders", "shipments")
    expect(role.can?("orders", "create")).to be(true)
    expect(role.can?("orders", "update")).to be(false)
    expect(role.can?("shipments", "create")).to be(false)

    role.replace_permissions!("orders" => %w[read])
    expect(role.screen_keys).to eq(%w[orders])
    expect(role.can_access?("shipments")).to be(false)
    expect(role.can?("orders", "create")).to be(false)
  end

  it "operations without read are dropped, since read is the prerequisite" do
    role = described_class.create!(name: "参照なし担当")
    role.replace_permissions!("orders" => %w[create update destroy],
                              "shipments" => %w[read update])
    expect(role.screen_keys).to eq(%w[shipments])
    expect(role.role_permissions.pluck(:screen_key)).to eq(%w[shipments])
  end

  it "permission row without read cannot hold other operations" do
    role = described_class.create!(name: "検証担当")
    permission = RolePermission.new(role: role, screen_key: "orders",
                                    can_read: false, can_create: true)
    expect(permission).not_to be_valid
    expect { permission.save!(validate: false) }
      .to raise_error(ActiveRecord::StatementInvalid)
  end

  it "admin role cannot hold permission rows" do
    permission = RolePermission.new(role: described_class.admin_role, screen_key: "orders")
    expect(permission).not_to be_valid
  end

  it "replace_permissions! does nothing for the admin role" do
    role = described_class.admin_role
    role.replace_permissions!("orders" => %w[read])
    expect(role.role_permissions).to be_empty
    expect(role.screen_keys).to eq(ScreenCatalog.keys)
  end

  it "role with users cannot be destroyed" do
    role = described_class.create!(name: "担当者")
    User.create!(email: "staff@example.com", name: "担当者", role: role, confirmed_at: Time.current,
                 password: "password1234", password_confirmation: "password1234")
    expect(role.destroy).to be(false)
  end
end
