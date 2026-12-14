# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Users and roles" do
  it "creates, edits and deletes a user with a role" do
    role = Role.create!(name: "出荷担当")
    role.replace_screen_keys!(%w[orders])

    post users_path, params: { user: { login_id: "shipper", name: "出荷担当者", role_id: role.id,
                                       active: true, password: "password1234",
                                       password_confirmation: "password1234" } }
    expect(response).to redirect_to(users_path)
    user = User.find_by!(login_id: "shipper")
    expect(user.role).to eq(role)

    get users_path
    expect(inertia_prop_values("users", "login_id")).to include("shipper")

    # パスワード未入力の更新ではパスワードは変わらない
    patch user_path(user), params: { user: { login_id: "shipper", name: "改名", role_id: role.id,
                                             active: true, password: "",
                                             password_confirmation: "" } }
    expect(response).to redirect_to(users_path)
    expect(User.authenticate("shipper", "password1234")).to be_present
    expect(user.reload.name).to eq("改名")

    delete user_path(user)
    expect(User.where(login_id: "shipper")).to be_empty
  end

  it "does not let a user delete themselves" do
    admin = User.find_by!(login_id: "admin")
    delete user_path(admin)
    expect(User.where(id: admin.id)).to exist
  end

  it "creates a custom role with screen permissions and edits them" do
    post roles_path, params: { role: { name: "閲覧担当", screen_keys: %w[dashboard orders] } }
    expect(response).to redirect_to(roles_path)
    role = Role.find_by!(name: "閲覧担当")
    expect(role.screen_keys).to contain_exactly("dashboard", "orders")

    patch role_path(role), params: { role: { name: "閲覧担当", screen_keys: %w[dashboard] } }
    expect(role.reload.screen_keys).to eq(%w[dashboard])

    delete role_path(role)
    expect(Role.where(name: "閲覧担当")).to be_empty
  end

  it "shows the admin role with all screens checked and rejects edits" do
    admin_role = Role.admin_role

    get edit_role_path(admin_role)
    expect(response).to have_http_status(:success)
    expect(inertia_props.dig("role", "editable")).to be(false)
    expect(inertia_props.dig("role", "screen_keys")).to eq(ScreenCatalog.keys)

    patch role_path(admin_role), params: { role: { name: "変更", screen_keys: [] } }
    expect(admin_role.reload.name).to eq(Role::ADMIN_NAME)

    delete role_path(admin_role)
    expect(Role.where(id: admin_role.id)).to exist
  end
end

RSpec.describe "Users and roles (validation and search)" do
  it "rejects invalid user and role registrations" do
    post users_path, params: { user: { login_id: "", name: "", role_id: Role.admin_role.id,
                                       active: true, password: "password1234",
                                       password_confirmation: "password1234" } }
    expect(response).to redirect_to(new_user_path)

    post roles_path, params: { role: { name: "", screen_keys: [] } }
    expect(response).to redirect_to(new_role_path)
  end

  it "filters users and roles by search params" do
    create_user_with_screens(%w[orders], login_id: "finder", role_name: "検索用ロール")

    get users_path, params: { login_id: "find" }
    expect(inertia_prop_values("users", "login_id")).to eq(%w[finder])

    get roles_path, params: { name: "検索用" }
    expect(inertia_prop_values("roles", "name")).to eq(%w[検索用ロール])
  end

  it "shows new and edit pages" do
    get new_user_path
    expect(inertia_component).to eq("users/new")
    get new_role_path
    expect(inertia_component).to eq("roles/new")
    expect(inertia_props["screen_groups"].map { |g| g["group"] }).to include("業務", "システム")

    user = User.find_by!(login_id: "admin")
    get edit_user_path(user)
    expect(inertia_component).to eq("users/edit")
  end
end

RSpec.describe "Users and roles (flat form params)" do
  it "accepts flat params from the Inertia form, including password and screen_keys" do
    post roles_path, params: { name: "平坦ロール", screen_keys: %w[orders shipments] }
    role = Role.find_by!(name: "平坦ロール")
    expect(role.screen_keys).to contain_exactly("orders", "shipments")

    post users_path, params: { login_id: "flatuser", name: "平坦ユーザー", role_id: role.id,
                               active: true, password: "password1234",
                               password_confirmation: "password1234" }
    expect(User.authenticate("flatuser", "password1234")).to be_present
  end
end

RSpec.describe "Users and roles (guards)" do
  it "rejects invalid updates and destroying a role that has users" do
    role = Role.create!(name: "担当ロール")
    user = create_user_with_screens(%w[orders], login_id: "guarduser", role_name: "別ロール")

    patch user_path(user), params: { user: { login_id: "", name: "", role_id: role.id,
                                             active: true } }
    expect(response).to redirect_to(edit_user_path(user))

    patch role_path(role), params: { role: { name: "", screen_keys: [] } }
    expect(response).to redirect_to(edit_role_path(role))

    delete role_path(user.role)
    expect(Role.where(id: user.role_id)).to exist
  end
end

RSpec.describe "Users list with inactive user" do
  it "shows the inactive label" do
    create_user_with_screens(%w[orders], login_id: "inactive1", role_name: "無効確認ロール")
    User.find_by!(login_id: "inactive1").update!(active: false)

    get users_path, params: { login_id: "inactive1" }
    expect(inertia_prop_values("users", "active_label")).to eq(%w[無効])
  end
end
