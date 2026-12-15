# frozen_string_literal: true

# ユーザー管理（登録・編集・削除・ロール割当・認証リンク再発行）。
# 登録時はメールアドレス・名前・ロールだけで未認証として作り、
# 認証リンクを送る。パスワードは本人が認証時に設定する。
# 編集時のパスワード変更は認証済みユーザーのみ（入力があったときだけ）。
class UsersController < ApplicationController
  def index
    scope = User.search(**filter_params_for(User))
    records, pagination = paginate(scope)
    render inertia: "users/index", props: {
      users: records.map { |user| serialize(user) },
      pagination: pagination,
      filters: filter_params_for(User)
    }
  end

  def new
    # ロールは未選択を初期値にする（変更忘れで管理者が作られるのを防ぐ）
    render inertia: "users/new", props: {
      user: { email: "", name: "", role_id: nil, active: true },
      roles: role_options
    }
  end

  def create
    user = User.new(user_params.except(:password, :password_confirmation))
    if user.save
      result = Users::ConfirmationLinkIssuer.call(user)
      if result.delivered?
        redirect_to users_path, notice: "認証リンクを #{user.email} へ送信しました"
      else
        # ユーザーは登録済み。再登録ではなく再発行で送り直せる
        redirect_to users_path,
                    alert: "ユーザーは登録しましたが、認証リンクの送信に失敗しました。" \
                           "一覧の「認証リンク再発行」から送り直してください"
      end
    else
      redirect_with_errors(new_user_path, user)
    end
  end

  def edit
    user = User.find(params[:id])
    render inertia: "users/edit", props: { user: serialize(user), roles: role_options }
  end

  def update
    user = User.find(params[:id])
    attrs = user_params
    # 未認証ユーザーのパスワードは本人が認証時に設定する（管理者は設定しない）
    attrs = attrs.except(:password, :password_confirmation) unless user.confirmed?
    if user.update(attrs)
      # 自分自身のパスワード変更では自分のセッションを失効させない
      refresh_session_password_stamp(user) if user.saved_change_to_password_digest?
      return if resend_confirmation_link_after_email_change(user)

      redirect_to users_path
    else
      redirect_with_errors(edit_user_path(user), user)
    end
  end

  # 認証リンクの再発行（未認証ユーザーのみ。古いリンクは無効になる）
  def reissue_confirmation
    user = User.find(params[:id])
    if user.confirmed?
      redirect_to users_path, inertia: { errors: { base: "認証済みのユーザーには再発行できません" } }
    else
      result = Users::ConfirmationLinkIssuer.call(user, reissue: true)
      if result.delivered?
        redirect_to users_path, notice: "認証リンクを #{user.email} へ再送しました"
      elsif result.already_confirmed?
        # 確認と発行の間に認証が完了していた場合
        redirect_to users_path, inertia: { errors: { base: "認証済みのユーザーには再発行できません" } }
      else
        redirect_to users_path,
                    alert: "認証リンクの送信に失敗しました。古いリンクはそのまま使えます。" \
                           "時間をおいて再発行してください"
      end
    end
  end

  def destroy
    user = User.find(params[:id])
    if user == current_user
      redirect_to users_path, inertia: { errors: { base: "自分自身は削除できません" } }
    else
      destroy_and_redirect(user, users_path)
    end
  end

  private

  # 未認証のままメールアドレスを変えたら、新しい宛先へリンクを送り直す
  # （古い宛先へ送ったリンクは無効になる。送信失敗時は古いリンクが残る）。
  # 送信失敗でリダイレクトした場合は true を返す
  def resend_confirmation_link_after_email_change(user)
    return false if user.confirmed? || !user.saved_change_to_email?

    result = Users::ConfirmationLinkIssuer.call(user, reissue: true)
    # その間に認証が完了していたら再送は不要
    return false if result.delivered? || result.already_confirmed?

    redirect_to users_path,
                alert: "認証リンクの送信に失敗しました。" \
                       "一覧の「認証リンク再発行」から送り直してください"
    true
  end

  def audit_action_name
    action_name == "reissue_confirmation" ? "reissue_confirmation" : super
  end

  def user_params
    # フォームは平坦に送る。password はカラムでないため wrap_parameters で
    # 作られるネストには含まれないので、トップレベルとネストの両方から拾う
    keys = %i[email name role_id active password password_confirmation]
    permitted = params.permit(*keys)
    permitted.merge!(params[:user].permit(*keys)) if params[:user].is_a?(ActionController::Parameters)
    # 編集時にパスワード未入力なら変更しない
    if permitted[:password].blank?
      permitted.delete(:password)
      permitted.delete(:password_confirmation)
    end
    permitted
  end

  def role_options
    Role.ordered.map { |role| { id: role.id, label: role.name } }
  end

  def serialize(user)
    {
      id: user.id,
      email: user.email,
      name: user.name,
      role_id: user.role_id,
      role_name: user.role.name,
      active: user.active,
      active_label: user.active? ? "有効" : "無効",
      confirmed: user.confirmed?,
      confirmed_label: user.confirmed? ? "認証済み" : "未認証",
      can_reissue_confirmation: !user.confirmed?,
      password_changeable: user.confirmed?,
      is_current_user: user == current_user
    }
  end
end
