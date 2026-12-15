# frozen_string_literal: true

# 画面のログイン認証と画面ごとのアクセス判定。
# 未ログインはログイン画面へ、権限の無い画面は403を返す（fail-closed）。
# ログインセッションはログインから12時間で期限切れとなり、期限を過ぎた
# 状態で画面遷移（リクエスト）したら強制ログアウトしてログイン画面へ戻す。
# ログイン後にパスワードが変更された場合も、変更前のセッションは失効する。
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
  # ログイン時刻と、その時点のパスワード変更時刻をセッションへ記録し、
  # 期限・失効判定の起点にする。
  # Action Cable の接続判定用に署名付きクッキーにもユーザーID・
  # パスワード変更時刻・ログイン時刻を置く。接続側でもログイン時刻から
  # 12時間を数えて判定するため、クッキーをコピーされても期限後は使えない。
  def sign_in(user)
    reset_session
    signed_in_at = Time.current.to_i
    session[:user_id] = user.id
    session[:signed_in_at] = signed_in_at
    session[:password_changed_at] = user.password_stamp
    set_cable_cookies(user, signed_in_at)
    @current_user = user
    AuditContext.user = user
  end

  # 自分自身のパスワードを変更した直後は、自分のセッションだけ
  # 失効させないよう記録を新しい変更時刻へ更新する。
  # ログイン時刻は元のまま（更新で期限を延ばさない）
  def refresh_session_password_stamp(user)
    return unless session[:user_id] == user.id

    session[:password_changed_at] = user.password_stamp
    set_cable_cookies(user, session[:signed_in_at].to_i)
  end

  # Action Cable 用クッキー一式。ブラウザ側期限もログインから12時間に
  # 揃えるが、期限の正は接続側のログイン時刻判定
  def set_cable_cookies(user, signed_in_at)
    expires_at = Time.zone.at(signed_in_at) + SESSION_LIFETIME
    cookies.signed[:user_id] = { value: user.id, httponly: true, same_site: :lax,
                                 expires: expires_at }
    cookies.signed[:password_stamp] = { value: user.password_stamp, httponly: true,
                                        same_site: :lax, expires: expires_at }
    cookies.signed[:signed_in_at] = { value: signed_in_at, httponly: true,
                                      same_site: :lax, expires: expires_at }
  end

  def sign_out
    user = current_user
    reset_session
    cookies.delete(:user_id)
    cookies.delete(:password_stamp)
    cookies.delete(:signed_in_at)
    @current_user = nil
    AuditContext.user = nil
    # 接続中の Action Cable も切る（再接続してもクッキーが無いため弾かれる）
    Users::DisconnectCableConnections.call(user)
  end

  def require_login
    return expire_session if current_user && session_expired?
    return invalidate_session if current_user && password_changed_since_login?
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

  # ログイン後にパスワードが変更されていたら、そのセッションは失効する
  # （管理者による再設定で侵害側のセッションも切るため）。
  # 変更時刻の記録が無いセッション（導入前にログインしたもの）は、
  # 確認できないため失効として扱う（fail-closed）。
  def password_changed_since_login?
    stamp = session[:password_changed_at]
    return true if stamp.nil?

    current_user.password_stamp > stamp.to_i
  end

  # 期限切れによる強制ログアウト。監査ログに通常のログアウトと区別できる
  # 操作（session_expired）で記録し、リクエスト行の二重記録を避ける。
  def expire_session
    force_sign_out(action: "session_expired",
                   alert: "セッションの有効期限（12時間）が切れたため、ログアウトしました。再度ログインしてください。")
  end

  # パスワード変更による強制ログアウト（操作 session_invalidated で記録）
  def invalidate_session
    force_sign_out(action: "session_invalidated",
                   alert: "パスワードが変更されたため、ログアウトしました。再度ログインしてください。")
  end

  def force_sign_out(action:, alert:)
    user = current_user
    signed_in_at = session[:signed_in_at]
    sign_out
    record_forced_sign_out(user, signed_in_at, action)
    session[:return_to] = request.fullpath if request.request_method == "GET"
    redirect_to login_path, alert: alert
  end

  def record_forced_sign_out(user, signed_in_at, action)
    AuditLog.record!(
      channel: "screen", feature: "sessions", action: action,
      ip_address: request.remote_ip, http_method: request.method,
      path: request.path, status_code: 302, user: user,
      details: { "signed_in_at" => signed_in_at && Time.zone.at(signed_in_at.to_i).iso8601 }
    )
    AuditContext.count_change!
  rescue => e
    # 監査の失敗で強制ログアウト自体を止めない
    Rails.logger.error("監査ログの記録に失敗しました: #{e.class}: #{e.message}")
  end

  # 画面権限の判定。入口コントローラとアクションから画面と操作
  # （参照・追加・編集・削除）を引き、その操作の権限が無ければ403。
  # 対応が無い入口・アクションも許可しない（対応漏れを黙って通さない）。
  def authorize_screen
    return unless current_user

    screen_key = ScreenCatalog.screen_key_for_controller(controller_path)
    operation = ScreenCatalog.operation_for(controller_path, action_name)
    return if screen_key && operation && current_user.can?(screen_key, operation)

    render inertia: "sessions/forbidden", props: {
      screen_label: screen_key ? ScreenCatalog.label_for(screen_key) : nil,
      operation_label: operation ? ScreenCatalog.operation_label_for(operation) : nil
    }, status: :forbidden
  end
end
