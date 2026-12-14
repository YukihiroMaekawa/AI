# frozen_string_literal: true

require "rails_helper"

RSpec.describe Role do
  # db:seed 済みの管理者が残っているDBでも前提が崩れないよう空にする
  before do
    User.delete_all
    RolePermission.delete_all
    Role.delete_all
  end

  it "admin role can access every screen and is not editable" do
    role = described_class.admin_role
    expect(role.admin?).to be(true)
    expect(role.editable?).to be(false)
    expect(role.screen_keys).to eq(ScreenCatalog.keys)
    expect(role.can_access?("roles")).to be(true)
    expect(role.role_permissions).to be_empty
  end

  it "admin role cannot be renamed or destroyed, and there is only one" do
    role = described_class.admin_role
    expect(role.update(name: "変更")).to be(false)
    expect(role.destroy).to be(false)
    expect(described_class.new(name: "別管理者", admin: true)).not_to be_valid
  end

  it "custom role permissions can be replaced, ignoring unknown screen keys" do
    role = described_class.create!(name: "出荷担当")
    role.replace_screen_keys!(%w[orders shipments unknown_screen])
    expect(role.screen_keys).to contain_exactly("orders", "shipments")

    role.replace_screen_keys!(%w[orders])
    expect(role.screen_keys).to eq(%w[orders])
    expect(role.can_access?("shipments")).to be(false)
  end

  it "admin role cannot hold permission rows" do
    permission = RolePermission.new(role: described_class.admin_role, screen_key: "orders")
    expect(permission).not_to be_valid
  end

  it "replace_screen_keys! does nothing for the admin role" do
    role = described_class.admin_role
    role.replace_screen_keys!(%w[orders])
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
