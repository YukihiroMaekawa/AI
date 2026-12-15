# frozen_string_literal: true

require "rails_helper"

# 本人のプロフィール画面（名前変更とパスワード再設定）。
# 画面権限の対象外で、権限の無いロールでも本人は使える。
RSpec.describe "Profile" do
  let(:staff) do
    create_user_with_screens([], email: "profile@example.com", role_name: "権限なしロール")
  end

  before { sign_in_as(staff) }

  def last_mail_token
    ActionMailer::Base.deliveries.last.text_part.body.decoded[/token=([A-Za-z0-9\-_]+)/, 1]
  end

  def last_mail_code
    ActionMailer::Base.deliveries.last.text_part.body.decoded[/\b(\d{6})\b/, 1]
  end

  it "shows the profile even without any screen permission" do
    get profile_path

    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("profiles/show")
    expect(inertia_props["profile"]).to include(
      "name" => staff.name, "email" => staff.email, "role_name" => "権限なしロール"
    )
  end

  it "updates only the name" do
    patch profile_path, params: { name: "新しい名前", email: "changed@example.com",
                                  role_id: Role.admin_role.id, active: false }

    expect(response).to redirect_to(profile_path)
    staff.reload
    expect(staff.name).to eq("新しい名前")
    expect(staff.email).to eq("profile@example.com")
    expect(staff.role_id).not_to eq(Role.admin_role.id)
    expect(staff.active?).to be(true)
  end

  it "rejects a blank name" do
    patch profile_path, params: { name: "  " }

    expect(response).to redirect_to(profile_path)
    expect(staff.reload.name).not_to be_blank
  end

  it "does not send a reset link when the current password is wrong" do
    expect do
      post request_profile_password_reset_path, params: { current_password: "wrong-password" }
    end.not_to change { ActionMailer::Base.deliveries.size }

    expect(response).to redirect_to(profile_path)
    expect(staff.reload.confirmation_token_digest).to be_nil
    log = AuditLog.where(feature: "users", action: "issue_password_reset").last
    expect(log.result).to eq("failure")
  end

  it "resets the password through the link and code, then signs out" do
    confirmed_at = staff.confirmed_at
    expect do
      post request_profile_password_reset_path,
           params: { current_password: AuthenticationHelpers::TEST_PASSWORD }
    end.to change { ActionMailer::Base.deliveries.size }.by(1)
    expect(response).to redirect_to(profile_path)
    expect(ActionMailer::Base.deliveries.last.subject).to eq("パスワード再設定のお願い")
    expect(staff.reload.confirmation_purpose).to eq("password_reset")
    token = last_mail_token
    expect(staff.confirmation_token_digest).not_to eq(token)

    # リンクを開くと確認コードが別メールで届く（アカウント認証と共通）
    get confirmation_path(token: token)
    expect(inertia_props["valid"]).to be(true)
    expect(inertia_props["title"]).to eq("パスワード再設定")
    expect(inertia_props["submit_label"]).to eq("パスワードを変更する")
    code = last_mail_code

    post confirmation_path, params: { token: token, confirmation_code: code,
                                      password: "newpassword1234",
                                      password_confirmation: "newpassword1234" }
    expect(response).to redirect_to(login_path)

    staff.reload
    expect(staff.confirmed_at).to eq(confirmed_at)
    expect(staff.confirmation_purpose).to be_nil
    expect(staff.confirmation_token_digest).to be_nil
    expect(staff.confirmation_code_digest).to be_nil
    expect(User.authenticate(staff.email, "newpassword1234")).to be_present
    expect(User.authenticate(staff.email, AuthenticationHelpers::TEST_PASSWORD)).to be_nil

    # 同じブラウザのセッションはログアウトされ、リンクは再利用できない
    get profile_path
    expect(response).to redirect_to(login_path)
    get confirmation_path(token: token)
    expect(inertia_props["valid"]).to be(false)

    actions = AuditLog.where(feature: "users").pluck(:action)
    expect(actions).to include("issue_password_reset", "issue_confirmation_code",
                               "reset_password")
    AuditLog.find_each do |log|
      expect(log.path.to_s).not_to include(token)
      expect(log.field_changes.to_s).not_to include(token)
      expect(log.field_changes.to_s).not_to include(code)
    end
  end

  it "invalidates the previous reset link when a new one is issued" do
    post request_profile_password_reset_path,
         params: { current_password: AuthenticationHelpers::TEST_PASSWORD }
    old_token = last_mail_token
    post request_profile_password_reset_path,
         params: { current_password: AuthenticationHelpers::TEST_PASSWORD }
    new_token = last_mail_token

    expect(old_token).not_to eq(new_token)
    get confirmation_path(token: old_token)
    expect(inertia_props["valid"]).to be(false)
    # 古いリンクは用途が分からないため、両方の案内を出す
    expect(inertia_props.dig("errors", "base")).to include("プロフィール画面から再度申請")
    get confirmation_path(token: new_token)
    expect(inertia_props["valid"]).to be(true)
  end

  it "rejects the reset link after the user is disabled" do
    post request_profile_password_reset_path,
         params: { current_password: AuthenticationHelpers::TEST_PASSWORD }
    token = last_mail_token
    staff.update!(active: false)

    get confirmation_path(token: token)
    expect(inertia_props["valid"]).to be(false)
    expect(inertia_props.dig("errors", "base")).to include("プロフィール画面から")
  end

  it "keeps the old reset link when the mail delivery fails" do
    post request_profile_password_reset_path,
         params: { current_password: AuthenticationHelpers::TEST_PASSWORD }
    old_token = last_mail_token
    allow(UserMailer).to receive(:confirmation_link).and_raise(StandardError, "smtp down")

    post request_profile_password_reset_path,
         params: { current_password: AuthenticationHelpers::TEST_PASSWORD }

    expect(response).to redirect_to(profile_path)
    expect(flash[:alert]).to include("送信に失敗しました")
    expect(User.find_by_confirmation_token(old_token)).to eq(staff)
    log = AuditLog.where(feature: "users", action: "issue_password_reset").last
    expect(log.result).to eq("failure")
  end

  it "does not issue a reset link for an unconfirmed user" do
    unconfirmed = User.create!(email: "pending-profile@example.com", name: "未認証",
                               role: Role.admin_role)
    result = nil
    expect do
      result = Users::ConfirmationLinkIssuer.call(unconfirmed, purpose: "password_reset")
    end.not_to change { ActionMailer::Base.deliveries.size }
    expect(result).to be_not_issuable
  end
end

RSpec.describe "Profile (unauthenticated)", :unauthenticated do
  it "redirects to login" do
    get profile_path
    expect(response).to redirect_to(login_path)

    patch profile_path, params: { name: "名前" }
    expect(response).to redirect_to(login_path)

    post request_profile_password_reset_path, params: { current_password: "password1234" }
    expect(response).to redirect_to(login_path)
  end
end
