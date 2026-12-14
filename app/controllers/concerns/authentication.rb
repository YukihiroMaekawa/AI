# frozen_string_literal: true

# 画面のログイン認証と画面ごとのアクセス判定。
# 未ログインはログイン画面へ、権限の無い画面は403を返す（fail-closed）。
# ログインセッションはログインから12時間で期限切れとなり、期限を過ぎた
# 状態で画面遷移（リクエスト）したら強制ログアウトしてログイン画面へ戻す。
# 公開APIは Api::V1::BaseController のAPIキー認証のままで、ここは通らない。
module Authentication
  extend ActiveSupport::Concern

  # ログインセッションの有効期間（ログイン時刻から数える。操作で延びない）
  SESSION_LIFETIME = 12.hours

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
  # ログイン時刻をセッションへ記録し、期限判定の起点にする。
  # Action Cable の接続判定用に署名付きクッキーにもユーザーIDを置く
  # （こちらもセッションと同じ12時間で切れる）。
  def sign_in(user)
    reset_session
    session[:user_id] = user.id
    session[:signed_in_at] = Time.current.to_i
    cookies.signed[:user_id] = { value: user.id, httponly: true, same_site: :lax,
                                 expires: SESSION_LIFETIME.from_now }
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
    return expire_session if current_user && session_expired?
    return if current_user

    session[:return_to] = request.fullpath if request.request_method == "GET"
    redirect_to login_path
  end

  # ログイン時刻が無いセッション（期限導入前にログインしたもの）は、
  # ログイン時刻を確認できないため期限切れとして扱う（fail-closed）。
  def session_expired?
    # ログイン時刻が無い場合は to_i が0となり、期限切れとして扱われる
    Time.current.to_i >= session[:signed_in_at].to_i + SESSION_LIFETIME.to_i
  end

  # 期限切れによる強制ログアウト。監査ログに通常のログアウトと区別できる
  # 操作（session_expired）で記録し、リクエスト行の二重記録を避ける。
  def expire_session
    user = current_user
    signed_in_at = session[:signed_in_at]
    sign_out
    record_session_expired(user, signed_in_at)
    session[:return_to] = request.fullpath if request.request_method == "GET"
    redirect_to login_path,
                alert: "セッションの有効期限（12時間）が切れたため、ログアウトしました。再度ログインしてください。"
  end

  def record_session_expired(user, signed_in_at)
    AuditLog.record!(
      channel: "screen", feature: "sessions", action: "session_expired",
      ip_address: request.remote_ip, http_method: request.method,
      path: request.path, status_code: 302, user: user,
      details: { "signed_in_at" => signed_in_at && Time.zone.at(signed_in_at.to_i).iso8601 }
    )
    AuditContext.count_change!
  rescue => e
    # 監査の失敗で強制ログアウト自体を止めない
    Rails.logger.error("監査ログの記録に失敗しました: #{e.class}: #{e.message}")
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
