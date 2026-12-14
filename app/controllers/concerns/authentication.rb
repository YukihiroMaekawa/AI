# frozen_string_literal: true

# 画面のログイン認証と画面ごとのアクセス判定。
# 未ログインはログイン画面へ、権限の無い画面は403を返す（fail-closed）。
# 公開APIは Api::V1::BaseController のAPIキー認証のままで、ここは通らない。
module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_login
    before_action :authorize_screen
    helper_method :current_user
  end

  private

  def current_user
    return @current_user if defined?(@current_user)

    @current_user = session[:user_id] ? User.find_for_session(session[:user_id]) : nil
  end

  # ログインを確立する（セッション固定化対策にセッションを作り直す）。
  # Action Cable の接続判定用に署名付きクッキーにもユーザーIDを置く。
  def sign_in(user)
    reset_session
    session[:user_id] = user.id
    cookies.signed[:user_id] = { value: user.id, httponly: true, same_site: :lax }
    @current_user = user
    AuditContext.user = user
  end

  def sign_out
    reset_session
    cookies.delete(:user_id)
    @current_user = nil
    AuditContext.user = nil
  end

  def require_login
    return if current_user

    session[:return_to] = request.fullpath if request.request_method == "GET"
    redirect_to login_path
  end

  # 画面権限の判定。入口コントローラに対応する画面キーが無い場合も
  # 許可しない（対応漏れを黙って通さない）。
  def authorize_screen
    return unless current_user

    screen_key = ScreenCatalog.screen_key_for_controller(controller_path)
    return if screen_key && current_user.can_access?(screen_key)

    render inertia: "sessions/forbidden", props: {
      screen_label: screen_key ? ScreenCatalog.label_for(screen_key) : nil
    }, status: :forbidden
  end
end
