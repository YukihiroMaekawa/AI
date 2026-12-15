# frozen_string_literal: true

# ログイン・ログアウト。ログイン失敗は理由を区別せず同じ文言で返し、
# 失敗回数が上限に達したら一定時間試行を止める（総当たり対策）。
class SessionsController < ApplicationController
  skip_before_action :require_login, only: %i[new create]
  skip_before_action :authorize_screen

  # 1分間に許すログイン失敗回数（IP＋メールアドレスごと）
  LOGIN_FAILURE_LIMIT = 10
  # 1分間に許すログイン失敗回数（IPごと。メールアドレスを変えながら
  # 試すパスワードスプレーを止める。共有回線の正規利用を止めないよう
  # メールアドレス単位より緩くする）
  LOGIN_FAILURE_IP_LIMIT = 30
  RATE_LIMIT_KEY_PREFIX = "login_rate_limit"
  # Redis 障害時は制限をスキップする（fail-open）。ログイン自体を
  # 止めない判断で、IP単位上限とダミー bcrypt 照合で緩和する

  def new
    return redirect_to root_path if current_user

    render inertia: "sessions/new", props: {}
  end

  def create
    email = params[:email].to_s.strip
    # 認証（bcrypt 照合）の前に試行枠を原子的に予約する。
    # 先に数えないと、照合の窓に並行試行を流して上限をすり抜けられる。
    # 失敗なら予約がそのまま失敗回数になり、成功なら下で戻す
    unless reserve_login_attempt(email).allowed?
      return render_login_error("ログイン試行が多すぎます。しばらく待ってから再試行してください")
    end

    user = User.authenticate(email, params[:password])
    if user
      clear_login_failures(email)
      return_to = safe_return_to(session[:return_to])
      sign_in(user)
      redirect_to return_to || root_path
    else
      render_login_error("メールアドレスまたはパスワードが正しくありません")
    end
  end

  def destroy
    user = current_user
    sign_out
    # ログアウトの監査行に操作ユーザーを残す
    AuditContext.user = user
    redirect_to login_path
  end

  private

  def audit_action_name
    { "create" => "login", "destroy" => "logout" }.fetch(action_name, action_name)
  end

  def render_login_error(message)
    AuditContext.result_override = "failure"
    redirect_to login_path, inertia: { errors: { base: message } }
  end

  def rate_limit_identifier(email)
    # 大文字小文字を変えて制限を回避できないよう正規化して数える
    "#{request.remote_ip}:#{User.normalize_email(email)}"
  end

  # 「IP＋メール」と「IP」の試行枠をまとめて予約する。
  # どちらかが上限なら、どちらも消費せずに拒否される
  def reserve_login_attempt(email)
    ApiRateLimiter.reserve(
      [ { identifier: rate_limit_identifier(email), limit: LOGIN_FAILURE_LIMIT },
        { identifier: ip_rate_limit_identifier, limit: LOGIN_FAILURE_IP_LIMIT } ],
      key_prefix: RATE_LIMIT_KEY_PREFIX
    )
  end

  # ログイン成功時は、そのメールアドレスの失敗回数を消す。
  # IP単位は予約分だけ戻す（他メールアドレスへの失敗回数まで
  # 消すと、自分のアカウントでIP制限をリセットできてしまうため）
  def clear_login_failures(email)
    ApiRateLimiter.reset(rate_limit_identifier(email), key_prefix: RATE_LIMIT_KEY_PREFIX)
    ApiRateLimiter.release(ip_rate_limit_identifier, key_prefix: RATE_LIMIT_KEY_PREFIX)
  end

  def ip_rate_limit_identifier
    "ip:#{request.remote_ip}"
  end

  # 戻り先は自サイト内のパスだけ許可する（オープンリダイレクト防止）
  def safe_return_to(path)
    return nil if path.blank?
    return nil unless path.start_with?("/") && !path.start_with?("//")

    path
  end
end
