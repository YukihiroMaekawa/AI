# frozen_string_literal: true

require "rails_helper"

RSpec.describe User do
  # db:seed 済みの管理者が残っているDBでも前提が崩れないよう空にする
  before do
    User.delete_all
    RolePermission.delete_all
    Role.delete_all
  end

  def create_user(login_id: "staff", role: nil, active: true)
    described_class.create!(login_id: login_id, name: "担当者", role: role || Role.admin_role,
                            active: active, password: "password1234",
                            password_confirmation: "password1234")
  end

  it "stores only a bcrypt digest, not the plain password" do
    user = create_user
    expect(user.password_digest).to start_with("$2a$")
    expect(user.password_digest).not_to include("password1234")
  end

  it "authenticates with the correct password only" do
    create_user
    expect(described_class.authenticate("staff", "password1234")).to be_present
    expect(described_class.authenticate("staff", "wrong-password")).to be_nil
    expect(described_class.authenticate("unknown", "password1234")).to be_nil
  end

  it "does not authenticate an inactive user" do
    create_user(active: false)
    expect(described_class.authenticate("staff", "password1234")).to be_nil
  end

  it "requires a unique login_id with allowed characters" do
    create_user
    duplicate = described_class.new(login_id: "staff", name: "別人", role: Role.admin_role,
                                    password: "password1234", password_confirmation: "password1234")
    expect(duplicate).not_to be_valid

    invalid = described_class.new(login_id: "日本語ID", name: "別人", role: Role.admin_role,
                                  password: "password1234", password_confirmation: "password1234")
    expect(invalid).not_to be_valid
  end

  it "grants all screens to an admin user and only permitted screens to a custom role" do
    admin = create_user(login_id: "admin")
    expect(admin.screen_keys).to eq(ScreenCatalog.keys)
    expect(admin.can_access?("audit_logs")).to be(true)

    role = Role.create!(name: "出荷担当")
    role.replace_screen_keys!(%w[orders shipments])
    staff = create_user(login_id: "shipper", role: role)
    expect(staff.screen_keys).to contain_exactly("orders", "shipments")
    expect(staff.can_access?("orders")).to be(true)
    expect(staff.can_access?("users")).to be(false)
  end

  it "protects the last active admin from deletion, deactivation and demotion" do
    admin = create_user(login_id: "admin")
    expect(admin.destroy).to be(false)
    expect(admin.errors[:base]).to be_present

    expect(admin.update(active: false)).to be(false)
    custom = Role.create!(name: "担当者")
    expect(admin.update(role: custom)).to be(false)

    create_user(login_id: "admin2")
    expect(admin.update(active: false)).to be(true)
  end
  it "inactive user has no screens" do
    user = create_user(active: false)
    expect(user.screen_keys).to eq([])
    expect(user.can_access?("orders")).to be(false)
  end

  it "find_for_session returns the user with role in one query and nil for unknown id" do
    user = create_user
    found = described_class.find_for_session(user.id)
    expect(found.login_id).to eq("staff")
    expect(found.role.name).to eq(Role::ADMIN_NAME)
    expect(described_class.find_for_session(-1)).to be_nil
  end
end
