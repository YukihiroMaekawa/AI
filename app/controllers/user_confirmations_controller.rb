# frozen_string_literal: true

# アカウント認証・パスワード再設定（未ログインで開く画面）。
# リンクを開くと6桁確認コードが別メールで届き、コード入力と
# パスワード設定で完了する。用途（confirmation / password_reset）で
# 見出しと案内文だけを切り替え、仕組みは共通。
# トークンはクエリで受け取り、監査ログのパスには残らない
# （request.path はクエリを含まない）。
class UserConfirmationsController < ApplicationController
  skip_before_action :require_login
  skip_before_action :authorize_screen

  # 用途ごとの表示文言（判断はサーバー側で済ませ、フロントは描画だけ）
  LABELS = {
    "confirmation" => {
      title: "アカウント認証",
      submit_label: "認証して有効化する",
      password_label: "パスワード",
      invalid_message: "認証リンクが正しくないか、有効期限が切れています。" \
                       "管理者に認証リンクの再発行を依頼してください",
      limit_message: "確認コードの発行上限に達しました。" \
                     "管理者に認証リンクの再発行を依頼してください",
      success_notice: "認証が完了しました。ログインしてください"
    },
    "password_reset" => {
      title: "パスワード再設定",
      submit_label: "パスワードを変更する",
      password_label: "新しいパスワード",
      invalid_message: "パスワード再設定リンクが正しくないか、有効期限が切れています。" \
                       "プロフィール画面からもう一度申請してください",
      limit_message: "確認コードの発行上限に達しました。" \
                     "プロフィール画面からもう一度申請してください",
      success_notice: "パスワードを変更しました。新しいパスワードでログインしてください"
    }
  }.freeze

  # リンクを開く。コードを発行して入力画面を表示する。
  # 有効なコードが発行済みなら再発行しない（開き直し・プリフェッチ対策）
  def show
    user = find_user
    return render_invalid unless user

    render_issue_result(user, Users::ConfirmationCodeIssuer.call(user, reuse_valid: true))
  end

  # 確認コードの再送（前のコードは無効になる。
  # クールダウン中・発行上限到達時は送らない）
  def resend_code
    user = find_user
    return render_invalid unless user

    result = Users::ConfirmationCodeIssuer.call(user)
    render_issue_result(user, result, notice: "確認コードを再送しました")
  end

  # コード入力＋パスワード設定で完了する
  def create
    result = Users::AccountConfirmer.call(
      token: params[:token], code: params[:confirmation_code],
      password: params[:password], password_confirmation: params[:password_confirmation]
    )
    if result.success?
      sign_out_if_self(result.user)
      redirect_to login_path, notice: labels_for(result.purpose)[:success_notice]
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

  # パスワード再設定を同じブラウザで完了した場合は、そのセッションも
  # ログアウトする（変更前のセッションを残さない。別ユーザーの
  # セッションには触らない）
  def sign_out_if_self(user)
    return unless current_user && current_user.id == user.id

    sign_out
    AuditContext.user = user
  end

  def labels_for(purpose)
    return LABELS.fetch(purpose) if LABELS.key?(purpose)

    # 用途が分からない（古いリンク・不明なトークン）場合は両方の案内を出す
    LABELS["confirmation"].merge(
      invalid_message: "リンクが正しくないか、有効期限が切れています。"                        "アカウント認証の場合は管理者に認証リンクの再発行を、"                        "パスワード再設定の場合はプロフィール画面から再度申請してください"
    )
  end

  def purpose_of(user)
    return nil unless user

    user.password_reset_link? ? "password_reset" : "confirmation"
  end

  def render_issue_result(user, result, notice: nil)
    return render_invalid if result.status == :invalid_link
    return render_form(user, notice: notice) if result.issued? || result.reused?

    AuditContext.result_override = "failure"
    render_form(user, error: issue_error_message(user, result.status))
  end

  def issue_error_message(user, status)
    return "確認コードの送信に失敗しました。" \
           "しばらく待ってから再送してください" if status == :delivery_failed
    return labels_for(purpose_of(user))[:limit_message] if status == :limit_reached

    "確認コードの再送は#{User::CONFIRMATION_CODE_RESEND_COOLDOWN.to_i}秒ほど" \
      "待ってからお試しください"
  end

  def render_form(user, error: nil, notice: nil, valid: user.present?)
    labels = labels_for(purpose_of(user))
    render inertia: "user_confirmations/show", props: {
      token: params[:token].to_s,
      email: valid ? user&.email : nil,
      valid: valid,
      title: labels[:title],
      submit_label: labels[:submit_label],
      password_label: labels[:password_label],
      code_ttl_seconds: User::CONFIRMATION_CODE_TTL.to_i,
      notice: notice,
      errors: error ? { base: error } : {}
    }
  end

  # 期限切れ等で使えないリンクでも、用途が分かれば案内文を合わせる
  def render_invalid
    AuditContext.result_override = "failure"
    user = User.find_by_confirmation_token(params[:token])
    render_form(user, valid: false,
                      error: labels_for(purpose_of(user))[:invalid_message])
  end
end
