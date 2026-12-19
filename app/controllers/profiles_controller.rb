# frozen_string_literal: true

# 本人のプロフィール画面（ヘッダーのユーザー名から開く）。
# 画面権限の対象ではなく、ログインしている本人だけが自分の情報を扱う。
# 変更できるのは名前だけ。パスワード再設定は現在のパスワード確認のうえで
# 認証リンク＋6桁確認コードのメールを送り、リンク先で新しい
# パスワードを設定する（アカウント認証と共通の仕組み）。
class ProfilesController < ApplicationController
  skip_before_action :authorize_screen

  # 現在のパスワード照合の失敗上限（1分間・IP＋ユーザーごと）。
  # ログイン失敗と同じ考え方で、照合前に試行枠を予約する
  CURRENT_PASSWORD_FAILURE_LIMIT = 10
  RATE_LIMIT_KEY_PREFIX = "profile_password_rate_limit"

  def show
    render inertia: "profiles/show", props: { profile: serialize(current_user) }
  end

  # 名前だけ変更できる（メールアドレス・ロール・有効／無効は管理者のみ）
  def update
    unless current_user.update(name: params[:name].to_s.strip)
      return redirect_with_errors(profile_path, current_user)
    end

    redirect_to profile_path, notice: "名前を変更しました"
  end

  # パスワード再設定リンクの発行。現在のパスワードが合っているときだけ
  # 本人のメールアドレスへリンクを送る
  def request_password_reset
    return render_rate_limited unless reserve_attempt.allowed?

    unless current_user.authenticate(params[:current_password].to_s)
      return redirect_to profile_path,
                         inertia: { errors: { current_password: "現在のパスワードが正しくありません" } }
    end
    ApiRateLimiter.reset(rate_limit_identifier, key_prefix: RATE_LIMIT_KEY_PREFIX)

    result = Users::ConfirmationLinkIssuer.call(current_user, purpose: "password_reset")
    unless result.delivered?
      AuditContext.result_override = "failure"
      return redirect_to profile_path,
                         alert: "パスワード再設定リンクの送信に失敗しました。" \
                                "時間をおいてもう一度お試しください"
    end

    redirect_to profile_path,
                notice: "パスワード再設定リンクを #{current_user.email} へ送信しました。" \
                        "リンクを開き、別メールで届く確認コードを入力して" \
                        "新しいパスワードを設定してください"
  end

  private

  def audit_action_name
    { "request_password_reset" => "issue_password_reset" }.fetch(action_name, action_name)
  end

  def render_rate_limited
    AuditContext.result_override = "failure"
    redirect_to profile_path,
                inertia: { errors: { current_password: "試行が多すぎます。" \
                                                       "しばらく待ってから再試行してください" } }
  end

  # bcrypt 照合の前に試行枠を原子的に予約する（並行試行で上限を
  # すり抜けさせない）。失敗なら予約がそのまま失敗回数になり、
  # 成功したらリセットする。Redis 障害時は fail-open（ログインと同じ）
  def reserve_attempt
    ApiRateLimiter.reserve(
      [ { identifier: rate_limit_identifier, limit: CURRENT_PASSWORD_FAILURE_LIMIT } ],
      key_prefix: RATE_LIMIT_KEY_PREFIX
    )
  end

  def rate_limit_identifier
    "#{request.remote_ip}:#{current_user.id}"
  end

  def serialize(user)
    {
      name: user.name,
      email: user.email,
      role_name: user.role.name
    }
  end
end
