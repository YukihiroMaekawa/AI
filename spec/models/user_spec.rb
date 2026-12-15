# frozen_string_literal: true

require "rails_helper"

RSpec.describe User do
  # db:seed 済みの管理者が残っているDBでも前提が崩れないよう空にする
  before do
    User.delete_all
    RolePermission.delete_all
    Role.delete_all
  end

  def create_user(email: "staff@example.com", role: nil, active: true, confirmed: true)
    attrs = { email: email, name: "担当者", role: role || Role.admin_role, active: active }
    if confirmed
      attrs.merge!(confirmed_at: Time.current, password: "password1234",
                   password_confirmation: "password1234")
    end
    described_class.create!(attrs)
  end

  it "stores only a bcrypt digest, not the plain password" do
    user = create_user
    expect(user.password_digest).to start_with("$2a$")
    expect(user.password_digest).not_to include("password1234")
  end

  it "authenticates with the correct password only" do
    create_user
    expect(described_class.authenticate("staff@example.com", "password1234")).to be_present
    expect(described_class.authenticate(" STAFF@example.com ", "password1234")).to be_present
    expect(described_class.authenticate("staff@example.com", "wrong-password")).to be_nil
    expect(described_class.authenticate("unknown@example.com", "password1234")).to be_nil
  end

  it "runs a dummy bcrypt check for unknown emails" do
    expect(BCrypt::Password).to receive(:new)
      .with(described_class::DUMMY_PASSWORD_DIGEST).and_call_original

    expect(described_class.authenticate("unknown@example.com", "password1234")).to be_nil
  end

  it "stamps password_changed_at when the password is set or changed" do
    user = create_user
    expect(user.password_changed_at).to be_present

    travel_to(1.hour.from_now) do
      user.update!(password: "new-password1234", password_confirmation: "new-password1234")
      expect(user.password_changed_at).to be_within(1.second).of(Time.current)
    end

    # パスワード以外の更新では変わらない
    stamped = user.password_changed_at
    user.update!(name: "改名")
    expect(user.password_changed_at).to eq(stamped)
  end

  it "does not authenticate an inactive user" do
    create_user(active: false)
    expect(described_class.authenticate("staff@example.com", "password1234")).to be_nil
  end

  it "does not authenticate an unconfirmed user and gives them no screens" do
    user = create_user(confirmed: false)
    expect(user.password_digest).to be_nil
    expect(described_class.authenticate("staff@example.com", "password1234")).to be_nil
    expect(user.screen_keys).to eq([])
    expect(user.can_access?("orders")).to be(false)
    expect(described_class.find_for_session(user.id)).to be_nil
  end

  it "requires a unique email address" do
    create_user
    duplicate = described_class.new(email: "STAFF@example.com", name: "別人",
                                    role: Role.admin_role)
    expect(duplicate).not_to be_valid

    invalid = described_class.new(email: "staff", name: "別人", role: Role.admin_role)
    expect(invalid).not_to be_valid
  end

  it "grants all screens to an admin user and only permitted screens to a custom role" do
    admin = create_user(email: "admin@example.com")
    expect(admin.screen_keys).to eq(ScreenCatalog.keys)
    expect(admin.can_access?("audit_logs")).to be(true)

    role = Role.create!(name: "出荷担当")
    role.replace_permissions!("orders" => ScreenCatalog.operation_keys, "shipments" => ScreenCatalog.operation_keys)
    staff = create_user(email: "shipper@example.com", role: role)
    expect(staff.screen_keys).to contain_exactly("orders", "shipments")
    expect(staff.can_access?("orders")).to be(true)
    expect(staff.can_access?("users")).to be(false)
  end

  it "protects the last active admin from deletion, deactivation and demotion" do
    admin = create_user(email: "admin@example.com")
    expect(admin.destroy).to be(false)
    expect(admin.errors[:base]).to be_present

    expect(admin.update(active: false)).to be(false)
    custom = Role.create!(name: "担当者")
    expect(admin.update(role: custom)).to be(false)

    # 未認証の管理者がいても、ログインできる管理者が他にいなければ守る
    create_user(email: "admin2@example.com", confirmed: false)
    expect(admin.update(active: false)).to be(false)

    create_user(email: "admin3@example.com")
    expect(admin.update(active: false)).to be(true)
  end

  it "protects the last admin even through a stale instance loaded before promotion" do
    admin_a = create_user(email: "admin-a@example.com")
    admin_b = create_user(email: "admin-b@example.com")
    custom = Role.create!(name: "担当者")
    stale = create_user(email: "promoted@example.com", role: custom)

    # 読み込み後に管理者へ昇格し、他の管理者が全員いなくなった状態
    User.find(stale.id).update!(role: Role.admin_role)
    admin_a.update!(active: false)
    admin_b.update!(active: false)

    expect(stale.update(active: false)).to be(false)
    expect(stale.destroy).to be(false)
    expect(User.find(stale.id).active?).to be(true)
  end

  it "protects the last admin from being unconfirmed" do
    admin = create_user(email: "admin@example.com")

    expect(admin.update(confirmed_at: nil)).to be(false)
    expect(admin.reload.confirmed?).to be(true)
  end

  it "inactive user has no screens" do
    user = create_user(active: false)
    expect(user.screen_keys).to eq([])
    expect(user.can_access?("orders")).to be(false)
  end

  it "find_for_session returns the user with role in one query and nil for unknown id" do
    user = create_user
    found = described_class.find_for_session(user.id)
    expect(found.email).to eq("staff@example.com")
    expect(found.role.name).to eq(Role::ADMIN_NAME)
    expect(described_class.find_for_session(-1)).to be_nil
  end

  describe "cable connection disconnect" do
    it "disconnects when the user is deactivated" do
      staff = create_user(role: Role.create!(name: "担当者"))
      expect(Users::DisconnectCableConnections).to receive(:call).with(staff)

      staff.update!(active: false)
    end

    it "disconnects when the password is changed" do
      user = create_user
      expect(Users::DisconnectCableConnections).to receive(:call).with(user)

      user.update!(password: "new-password1234", password_confirmation: "new-password1234")
    end

    it "disconnects when the user is destroyed" do
      staff = create_user(role: Role.create!(name: "担当者"))
      expect(Users::DisconnectCableConnections).to receive(:call).with(staff)

      staff.destroy!
    end

    it "does not disconnect on unrelated updates or reactivation" do
      staff = create_user(role: Role.create!(name: "担当者"), active: false)
      expect(Users::DisconnectCableConnections).not_to receive(:call)

      staff.update!(name: "改名")
      staff.update!(active: true)
    end
  end
end
