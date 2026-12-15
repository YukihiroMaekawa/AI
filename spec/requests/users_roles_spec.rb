# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Users and roles" do
  it "creates, edits and deletes a user with a role" do
    role = Role.create!(name: "出荷担当")
    role.replace_permissions!("orders" => ScreenCatalog.operation_keys)

    # 登録時は未認証で、パスワードは受け付けず認証リンクが送られる
    expect do
      post users_path, params: { user: { email: "shipper@example.com", name: "出荷担当者",
                                         role_id: role.id, active: true,
                                         password: "password1234",
                                         password_confirmation: "password1234" } }
    end.to change { ActionMailer::Base.deliveries.size }.by(1)
    expect(response).to redirect_to(users_path)
    user = User.find_by!(email: "shipper@example.com")
    expect(user.role).to eq(role)
    expect(user.confirmed?).to be(false)
    expect(user.password_digest).to be_nil
    expect(ActionMailer::Base.deliveries.last.to).to eq(%w[shipper@example.com])

    get users_path
    expect(inertia_prop_values("users", "email")).to include("shipper@example.com")
    expect(inertia_prop_values("users", "confirmed_label")).to include("未認証")

    patch user_path(user), params: { user: { email: "shipper@example.com", name: "改名",
                                             role_id: role.id, active: true } }
    expect(response).to redirect_to(users_path)
    expect(user.reload.name).to eq("改名")

    delete user_path(user)
    expect(User.where(email: "shipper@example.com")).to be_empty
  end

  it "does not let a user delete themselves" do
    admin = User.find_by!(email: "admin@example.com")
    delete user_path(admin)
    expect(User.where(id: admin.id)).to exist
  end

  it "creates a custom role with per-operation screen permissions and edits them" do
    post roles_path, params: { role: { name: "閲覧担当",
                                       permissions: { "dashboard" => %w[read],
                                                      "orders" => %w[read create] } } }
    expect(response).to redirect_to(roles_path)
    role = Role.find_by!(name: "閲覧担当")
    expect(role.screen_keys).to contain_exactly("dashboard", "orders")
    expect(role.can?("orders", "create")).to be(true)
    expect(role.can?("orders", "update")).to be(false)
    expect(role.can?("orders", "destroy")).to be(false)

    patch role_path(role), params: { role: { name: "閲覧担当",
                                             permissions: { "dashboard" => %w[read] } } }
    expect(role.reload.screen_keys).to eq(%w[dashboard])

    delete role_path(role)
    expect(Role.where(name: "閲覧担当")).to be_empty
  end

  it "drops operations granted without read permission" do
    post roles_path, params: { name: "参照なし担当",
                               permissions: { "orders" => %w[create update destroy],
                                              "shipments" => %w[read update] } }
    role = Role.find_by!(name: "参照なし担当")
    expect(role.screen_keys).to eq(%w[shipments])
    expect(role.can?("orders", "create")).to be(false)
  end

  it "shows the admin role with all screens checked and rejects edits" do
    admin_role = Role.admin_role

    get edit_role_path(admin_role)
    expect(response).to have_http_status(:success)
    expect(inertia_props.dig("role", "editable")).to be(false)
    expect(inertia_props.dig("role", "permissions").keys).to eq(ScreenCatalog.keys)
    expect(inertia_props.dig("role", "permissions", "orders"))
      .to contain_exactly(*ScreenCatalog.operation_keys)

    patch role_path(admin_role), params: { role: { name: "変更", permissions: {} } }
    expect(admin_role.reload.name).to eq(Role::ADMIN_NAME)

    delete role_path(admin_role)
    expect(Role.where(id: admin_role.id)).to exist
  end
end

RSpec.describe "Users and roles (validation and search)" do
  it "rejects invalid user and role registrations" do
    post users_path, params: { user: { email: "", name: "", role_id: Role.admin_role.id,
                                       active: true, password: "password1234",
                                       password_confirmation: "password1234" } }
    expect(response).to redirect_to(new_user_path)

    # ロール未選択では登録できない
    post users_path, params: { email: "norole@example.com", name: "未選択", role_id: nil,
                               active: true }
    expect(response).to redirect_to(new_user_path)
    expect(User.where(email: "norole@example.com")).to be_empty

    post roles_path, params: { role: { name: "", permissions: {} } }
    expect(response).to redirect_to(new_role_path)
  end

  it "filters users and roles by search params" do
    create_user_with_screens(%w[orders], email: "finder@example.com", role_name: "検索用ロール")

    get users_path, params: { email: "find" }
    expect(inertia_prop_values("users", "email")).to eq(%w[finder@example.com])

    get roles_path, params: { name: "検索用" }
    expect(inertia_prop_values("roles", "name")).to eq(%w[検索用ロール])
  end

  it "shows new and edit pages" do
    get new_user_path
    expect(inertia_component).to eq("users/new")
    # ロール未選択が初期値（変更忘れで管理者を作らない）
    expect(inertia_props.dig("user", "role_id")).to be_nil
    get new_role_path
    expect(inertia_component).to eq("roles/new")
    expect(inertia_props["screen_groups"].map { |g| g["group"] }).to include("業務", "システム")

    user = User.find_by!(email: "admin@example.com")
    get edit_user_path(user)
    expect(inertia_component).to eq("users/edit")
  end
end

RSpec.describe "Users and roles (flat form params)" do
  it "accepts flat params from the Inertia form, including permissions" do
    post roles_path, params: { name: "平坦ロール",
                               permissions: { "orders" => %w[read update],
                                              "shipments" => %w[read] } }
    role = Role.find_by!(name: "平坦ロール")
    expect(role.screen_keys).to contain_exactly("orders", "shipments")
    expect(role.can?("orders", "update")).to be(true)
    expect(role.can?("shipments", "update")).to be(false)

    post users_path, params: { email: "flatuser@example.com", name: "平坦ユーザー",
                               role_id: role.id, active: true }
    user = User.find_by!(email: "flatuser@example.com")
    expect(user.confirmed?).to be(false)
  end
end

RSpec.describe "Users and roles (guards)" do
  it "rejects invalid updates and destroying a role that has users" do
    role = Role.create!(name: "担当ロール")
    user = create_user_with_screens(%w[orders], email: "guarduser@example.com", role_name: "別ロール")

    patch user_path(user), params: { user: { email: "", name: "", role_id: role.id,
                                             active: true } }
    expect(response).to redirect_to(edit_user_path(user))

    patch role_path(role), params: { role: { name: "", permissions: {} } }
    expect(response).to redirect_to(edit_role_path(role))

    delete role_path(user.role)
    expect(Role.where(id: user.role_id)).to exist
  end
end

RSpec.describe "Users list with inactive user" do
  it "shows the inactive label" do
    create_user_with_screens(%w[orders], email: "inactive1@example.com", role_name: "無効確認ロール")
    User.find_by!(email: "inactive1@example.com").update!(active: false)

    get users_path, params: { email: "inactive1" }
    expect(inertia_prop_values("users", "active_label")).to eq(%w[無効])
  end
end
