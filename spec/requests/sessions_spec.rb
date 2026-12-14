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
    expect(menu_screens).to eq(ScreenCatalog.keys)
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

  it "logs out and requires login again" do
    sign_in_as(create_admin_user)

    delete logout_path

    expect(response).to redirect_to(login_path)
    log = AuditLog.where(feature: "sessions", action: "logout").last
    expect(log.user_label).to be_present
    get products_path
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
end
