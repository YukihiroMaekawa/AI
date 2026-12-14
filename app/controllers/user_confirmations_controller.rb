# frozen_string_literal: true

# アカウント認証（未ログインで開く画面）。
# 認証リンクを開くと6桁確認コードが別メールで届き、コード入力と
# パスワード設定で有効化する。トークンはクエリで受け取り、
# 監査ログのパスには残らない（request.path はクエリを含まない）。
class UserConfirmationsController < ApplicationController
  skip_before_action :require_login
  skip_before_action :authorize_screen

  INVALID_MESSAGE = "認証リンクが正しくないか、有効期限が切れています。" \
                    "管理者に認証リンクの再発行を依頼してください"

  # 認証リンクを開く。コードを発行して入力画面を表示する
  def show
    user = find_user
    return render_invalid unless user

    Users::ConfirmationCodeIssuer.call(user)
    render_form(user)
  end

  # 確認コードの再送（前のコードは無効になる）
  def resend_code
    user = find_user
    return render_invalid unless user

    Users::ConfirmationCodeIssuer.call(user)
    render_form(user, notice: "確認コードを再送しました")
  end

  # コード入力＋パスワード設定で有効化する
  def create
    result = Users::AccountConfirmer.call(
      token: params[:token], code: params[:code],
      password: params[:password], password_confirmation: params[:password_confirmation]
    )
    if result.success?
      redirect_to login_path, notice: "認証が完了しました。ログインしてください"
    else
      AuditContext.result_override = "failure"
      render_form(result.user, error: result.error)
    end
  end

  private

  def audit_action_name
    { "show" => "issue_confirmation_code", "resend_code" => "issue_confirmation_code",
      "create" => "confirm_account" }.fetch(action_name, action_name)
  end

  def find_user
    user = User.find_by_confirmation_token(params[:token])
    user if user&.confirmation_link_valid?
  end

  def render_form(user, error: nil, notice: nil)
    render inertia: "user_confirmations/show", props: {
      token: params[:token].to_s,
      email: user&.email,
      valid: user.present?,
      code_ttl_seconds: User::CONFIRMATION_CODE_TTL.to_i,
      notice: notice,
      errors: error ? { base: error } : {}
    }
  end

  def render_invalid
    AuditContext.result_override = "failure"
    render_form(nil, error: INVALID_MESSAGE)
  end
end
