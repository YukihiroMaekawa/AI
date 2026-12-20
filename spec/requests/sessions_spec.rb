# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Sessions", :unauthenticated do
  it "redirects unauthenticated screen requests to the login page" do
    get products_path
    expect(response).to redirect_to(login_path)
  end

  it "shows the login page" do
    get login_path
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("sessions/new")
  end

  it "logs in with correct credentials and records the user in the audit log" do
    user = create_admin_user

    post login_path, params: { email: "admin@example.com", password: AuthenticationHelpers::TEST_PASSWORD }

    expect(response).to redirect_to(root_path)
    log = AuditLog.where(feature: "sessions", action: "login").last
    expect(log.result).to eq("success")
    expect(log.user_id).to eq(user.id)
    expect(log.user_label).to eq(user.label)

    get products_path
    expect(response).to have_http_status(:success)
    expect(inertia_props.dig("auth", "user", "email")).to eq("admin@example.com")
    menu_screens = inertia_props.dig("auth", "menu").flat_map { |g| g["items"].map { |i| i["screen"] } }
    visible_screen_keys = ScreenCatalog::SCREENS.filter_map do |screen|
      screen[:key] unless screen[:show_in_menu] == false
    end
    expect(menu_screens).to eq(visible_screen_keys)
  end

  it "returns to the originally requested page after login" do
    create_admin_user
    get products_path

    post login_path, params: { email: "admin@example.com", password: AuthenticationHelpers::TEST_PASSWORD }

    expect(response).to redirect_to(products_path)
  end

  it "rejects wrong passwords without revealing which field was wrong" do
    create_admin_user

    post login_path, params: { email: "admin@example.com", password: "wrong-password" }

    expect(response).to redirect_to(login_path)
    log = AuditLog.where(feature: "sessions", action: "login").last
    expect(log.result).to eq("failure")
    expect(log.user_id).to be_nil

    get products_path
    expect(response).to redirect_to(login_path)
  end

  it "blocks further attempts after repeated login failures" do
    create_admin_user
    redis = FakeRedis.new
    allow(ApiRateLimiter).to receive(:redis).and_return(redis)

    SessionsController::LOGIN_FAILURE_LIMIT.times do
      post login_path, params: { email: "admin@example.com", password: "wrong-password" }
    end
    # 上限到達後は正しいパスワードでも止める
    post login_path, params: { email: "admin@example.com", password: AuthenticationHelpers::TEST_PASSWORD }

    expect(response).to redirect_to(login_path)
    get products_path
    expect(response).to redirect_to(login_path)
  end

  it "counts login failures regardless of email letter case" do
    create_admin_user
    redis = FakeRedis.new
    allow(ApiRateLimiter).to receive(:redis).and_return(redis)

    SessionsController::LOGIN_FAILURE_LIMIT.times do |i|
      email = i.even? ? "admin@example.com" : "ADMIN@EXAMPLE.COM"
      post login_path, params: { email: email, password: "wrong-password" }
    end
    post login_path, params: { email: "Admin@Example.com",
                               password: AuthenticationHelpers::TEST_PASSWORD }

    expect(response).to redirect_to(login_path)
    get products_path
    expect(response).to redirect_to(login_path)
  end

  it "logs out and requires login again" do
    sign_in_as(create_admin_user)

    delete logout_path

    expect(response).to redirect_to(login_path)
    log = AuditLog.where(feature: "sessions", action: "logout").last
    expect(log.user_label).to be_present
    get products_path
    expect(response).to redirect_to(login_path)
  end

  it "issues cable cookies with the login time and disconnects cable on logout" do
    user = create_admin_user
    sign_in_as(user)

    expect(response.cookies["user_id"]).to be_present
    expect(response.cookies["password_stamp"]).to be_present
    expect(response.cookies["signed_in_at"]).to be_present

    expect(Users::DisconnectCableConnections).to receive(:call)
      .with(an_object_having_attributes(id: user.id))
    delete logout_path

    expect(response).to redirect_to(login_path)
  end

  it "forbids screens the role cannot access and hides them from shared props" do
    user = create_user_with_screens(%w[dashboard orders])
    sign_in_as(user)

    get orders_path
    expect(response).to have_http_status(:success)
    menu_screens = inertia_props.dig("auth", "menu").flat_map { |g| g["items"].map { |i| i["screen"] } }
    expect(menu_screens).to contain_exactly("dashboard", "orders")

    get products_path
    expect(response).to have_http_status(:forbidden)
    expect(inertia_component).to eq("sessions/forbidden")
    expect(inertia_props["screen_label"]).to eq("商品マスター")

    post products_path, params: { product: { code: "SKU-X", name: "商品", category: "食品",
                                              weight_grams: 100, packing_type: "small" } }
    expect(response).to have_http_status(:forbidden)
    expect(Product.where(code: "SKU-X")).to be_empty
  end

  it "enforces per-operation permissions on the server (read-only role)" do
    warehouse = Warehouse.find_or_create_by!(code: "MAIN") { |w| w.name = "メイン倉庫" }
    user = create_user_with_screens(%w[dashboard warehouses], operations: %w[read])
    sign_in_as(user)

    get warehouses_path
    expect(response).to have_http_status(:success)
    expect(inertia_props.dig("auth", "permissions", "warehouses"))
      .to eq("read" => true, "create" => false, "update" => false, "destroy" => false)

    get new_warehouse_path
    expect(response).to have_http_status(:forbidden)
    expect(inertia_props["operation_label"]).to eq("追加")

    post warehouses_path, params: { warehouse: { code: "EAST", name: "東日本倉庫" } }
    expect(response).to have_http_status(:forbidden)
    expect(Warehouse.where(code: "EAST")).to be_empty

    get edit_warehouse_path(warehouse)
    expect(response).to have_http_status(:forbidden)
    expect(inertia_props["operation_label"]).to eq("編集")

    patch warehouse_path(warehouse), params: { warehouse: { name: "改名" } }
    expect(response).to have_http_status(:forbidden)
    expect(warehouse.reload.name).to eq(warehouse.name)

    delete warehouse_path(warehouse)
    expect(response).to have_http_status(:forbidden)
    expect(Warehouse.where(id: warehouse.id)).to exist
  end

  it "allows only the granted operations (read + create role)" do
    user = create_user_with_screens(%w[dashboard warehouses], operations: %w[read create])
    sign_in_as(user)

    post warehouses_path, params: { warehouse: { code: "EAST", name: "東日本倉庫" } }
    expect(response).to redirect_to(warehouses_path)
    warehouse = Warehouse.find_by!(code: "EAST")

    patch warehouse_path(warehouse), params: { warehouse: { name: "改名" } }
    expect(response).to have_http_status(:forbidden)
    expect(warehouse.reload.name).to eq("東日本倉庫")

    delete warehouse_path(warehouse)
    expect(response).to have_http_status(:forbidden)
    expect(Warehouse.where(id: warehouse.id)).to exist
  end

  it "redirects to the top page when opening the login page while logged in" do
    sign_in_as(create_admin_user)
    get login_path
    expect(response).to redirect_to(root_path)
  end

  it "records the operating user on screen changes" do
    user = create_admin_user
    sign_in_as(user)

    post suppliers_path, params: { supplier: { code: "SUP-AUTH", name: "仕入先" } }

    log = AuditLog.where(feature: "suppliers", action: "created").last
    expect(log.user_id).to eq(user.id)
    expect(log.user_label).to eq(user.label)
  end

  it "keeps the session valid within 12 hours of login" do
    sign_in_as(create_admin_user)

    travel_to(11.hours.from_now + 59.minutes) do
      get products_path
      expect(response).to have_http_status(:success)
    end
  end

  it "forces logout on screen transition once 12 hours have passed since login" do
    user = create_admin_user
    sign_in_as(user)

    travel_to(12.hours.from_now) do
      get products_path
    end

    expect(response).to redirect_to(login_path)
    expect(flash[:alert]).to include("セッションの有効期限")
    log = AuditLog.where(feature: "sessions", action: "session_expired").last
    expect(log.user_id).to eq(user.id)
    expect(log.user_label).to eq(user.label)
    expect(log.details["signed_in_at"]).to be_present

    # 強制ログアウト後は未ログインとして扱われ、再ログインで元の画面へ戻る
    get products_path
    expect(response).to redirect_to(login_path)
    post login_path, params: { email: "admin@example.com", password: AuthenticationHelpers::TEST_PASSWORD }
    expect(response).to redirect_to(products_path)
  end

  it "rejects writes after the session has expired" do
    sign_in_as(create_admin_user)

    travel_to(12.hours.from_now) do
      post suppliers_path, params: { supplier: { code: "SUP-EXP", name: "仕入先" } }
    end

    expect(response).to redirect_to(login_path)
    expect(Supplier.where(code: "SUP-EXP")).to be_empty
  end

  it "invalidates the session when the password is changed after login" do
    user = create_admin_user
    sign_in_as(user)
    get products_path
    expect(response).to have_http_status(:success)

    # 管理者による再設定を想定（別経路でパスワードが変わる）
    user.update!(password: "reset-password1234", password_confirmation: "reset-password1234")

    get products_path
    expect(response).to redirect_to(login_path)
    expect(flash[:alert]).to include("パスワードが変更されたため")
    log = AuditLog.where(feature: "sessions", action: "session_invalidated").last
    expect(log.user_id).to eq(user.id)

    # 新しいパスワードではログインできる
    post login_path, params: { email: "admin@example.com", password: "reset-password1234" }
    expect(response).to redirect_to(products_path)
  end

  it "keeps the session when changing one's own password" do
    user = create_admin_user
    sign_in_as(user)

    patch user_path(user), params: { user: { email: user.email, name: user.name,
                                             role_id: user.role_id, active: true,
                                             password: "my-new-password1234",
                                             password_confirmation: "my-new-password1234" } }
    expect(response).to redirect_to(users_path)

    get products_path
    expect(response).to have_http_status(:success)
  end

  it "clears the email failure count on successful login" do
    create_admin_user
    redis = FakeRedis.new
    allow(ApiRateLimiter).to receive(:redis).and_return(redis)

    # 上限手前まで失敗しても、成功すればそのメールアドレスの失敗回数は消える
    2.times do
      (SessionsController::LOGIN_FAILURE_LIMIT - 1).times do
        post login_path, params: { email: "admin@example.com", password: "wrong-password" }
      end
      post login_path, params: { email: "admin@example.com",
                                 password: AuthenticationHelpers::TEST_PASSWORD }
      expect(response).to redirect_to(root_path)
      delete logout_path
    end
  end

  it "returns only the reserved IP slot on successful login, keeping other failures" do
    create_admin_user
    redis = FakeRedis.new
    allow(ApiRateLimiter).to receive(:redis).and_return(redis)

    # IP上限の1つ手前まで他メールアドレスで失敗させる
    (SessionsController::LOGIN_FAILURE_IP_LIMIT - 1).times do |i|
      post login_path, params: { email: "spray#{i}@example.com", password: "wrong-password" }
    end
    # 成功ログインは予約したIP枠を戻すだけなので、失敗回数は消えない
    post login_path, params: { email: "admin@example.com",
                               password: AuthenticationHelpers::TEST_PASSWORD }
    expect(response).to redirect_to(root_path)
    delete logout_path

    post login_path, params: { email: "spray-last@example.com", password: "wrong-password" }
    post login_path, params: { email: "admin@example.com",
                               password: AuthenticationHelpers::TEST_PASSWORD }
    expect(response).to redirect_to(login_path)
    get products_path
    expect(response).to redirect_to(login_path)
  end

  it "blocks login attempts from an IP after failures across many emails" do
    create_admin_user
    redis = FakeRedis.new
    allow(ApiRateLimiter).to receive(:redis).and_return(redis)

    # メールアドレスを変えながらの失敗（パスワードスプレー）もIP単位で止める
    SessionsController::LOGIN_FAILURE_IP_LIMIT.times do |i|
      post login_path, params: { email: "spray#{i}@example.com", password: "wrong-password" }
    end
    post login_path, params: { email: "admin@example.com",
                               password: AuthenticationHelpers::TEST_PASSWORD }

    expect(response).to redirect_to(login_path)
    get products_path
    expect(response).to redirect_to(login_path)
  end
end
