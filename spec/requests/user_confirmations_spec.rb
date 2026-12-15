# frozen_string_literal: true

require "rails_helper"

RSpec.describe "User confirmations", :unauthenticated do
  let(:role) { Role.admin_role }
  let(:user) do
    User.create!(email: "newcomer@example.com", name: "新人", role: role)
  end

  # 認証リンクを発行し、メール本文からトークンを取り出す
  def issue_link(target = user)
    Users::ConfirmationLinkIssuer.call(target)
    mail = ActionMailer::Base.deliveries.last
    mail.text_part.body.decoded[/token=([A-Za-z0-9\-_]+)/, 1]
  end

  # 認証画面を開いてコードを発行し、メール本文からコードを取り出す
  def open_link_and_get_code(token)
    get confirmation_path(token: token)
    mail = ActionMailer::Base.deliveries.last
    mail.text_part.body.decoded[/\b(\d{6})\b/, 1]
  end

  it "confirms the account with the link and code, then allows login" do
    token = issue_link
    expect(user.reload.confirmation_token_digest).to be_present
    expect(user.confirmation_token_digest).not_to eq(token)

    code = open_link_and_get_code(token)
    expect(response).to have_http_status(:success)
    expect(inertia_component).to eq("user_confirmations/show")
    expect(inertia_props["valid"]).to be(true)
    expect(inertia_props["title"]).to eq("アカウント認証")
    expect(inertia_props["submit_label"]).to eq("認証して有効化する")
    expect(user.reload.confirmation_code_digest).not_to eq(code)

    post confirmation_path, params: { token: token, confirmation_code: code,
                                      password: "password1234",
                                      password_confirmation: "password1234" }
    expect(response).to redirect_to(login_path)
    user.reload
    expect(user.confirmed?).to be(true)
    expect(user.confirmation_token_digest).to be_nil
    expect(user.confirmation_code_digest).to be_nil
    expect(User.authenticate("newcomer@example.com", "password1234")).to be_present

    # リンクは1回だけ使える
    get confirmation_path(token: token)
    expect(inertia_props["valid"]).to be(false)
  end

  it "records issuance, code issuance and confirmation in the audit log without secrets" do
    # リンク発行は管理者の登録リクエストの中で記録される
    sign_in_as(create_admin_user)
    post users_path, params: { email: "audited@example.com", name: "監査対象", role_id: role.id,
                               active: true }
    token = ActionMailer::Base.deliveries.last.text_part.body.decoded[/token=([A-Za-z0-9\-_]+)/, 1]
    delete logout_path
    code = open_link_and_get_code(token)
    post confirmation_path, params: { token: token, confirmation_code: code,
                                      password: "password1234",
                                      password_confirmation: "password1234" }

    actions = AuditLog.where(feature: "users").pluck(:action)
    expect(actions).to include("issue_confirmation", "issue_confirmation_code", "confirm_account")
    AuditLog.find_each do |log|
      expect(log.path.to_s).not_to include(token)
      expect(log.field_changes.to_s).not_to include(token)
      expect(log.field_changes.to_s).not_to include(code)
    end
  end

  it "rejects an expired link" do
    token = issue_link
    user.update!(confirmation_sent_at: 61.minutes.ago)

    get confirmation_path(token: token)
    expect(inertia_props["valid"]).to be(false)
  end

  it "rejects a wrong code and invalidates it after 5 failures" do
    token = issue_link
    code = open_link_and_get_code(token)
    wrong = code == "000000" ? "000001" : "000000"

    5.times do
      post confirmation_path, params: { token: token, confirmation_code: wrong,
                                        password: "password1234",
                                        password_confirmation: "password1234" }
      expect(inertia_props["valid"]).to be(true)
    end
    expect(user.reload.confirmed?).to be(false)
    expect(user.confirmation_code_digest).to be_nil
    log = AuditLog.where(feature: "users", action: "confirm_account").last
    expect(log.result).to eq("failure")

    # 上限到達後は正しいコードでも通らない（再送が必要）
    post confirmation_path, params: { token: token, confirmation_code: code,
                                      password: "password1234",
                                      password_confirmation: "password1234" }
    expect(user.reload.confirmed?).to be(false)
  end

  it "rejects an expired code but accepts a resent one" do
    token = issue_link
    code = open_link_and_get_code(token)
    user.update!(confirmation_code_sent_at: 61.seconds.ago)

    post confirmation_path, params: { token: token, confirmation_code: code,
                                      password: "password1234",
                                      password_confirmation: "password1234" }
    expect(user.reload.confirmed?).to be(false)

    post resend_confirmation_code_path, params: { token: token }
    new_code = ActionMailer::Base.deliveries.last.text_part.body.decoded[/\b(\d{6})\b/, 1]
    post confirmation_path, params: { token: token, confirmation_code: new_code,
                                      password: "password1234",
                                      password_confirmation: "password1234" }
    expect(user.reload.confirmed?).to be(true)
  end

  it "does not consume the code when the password confirmation mismatches" do
    token = issue_link
    code = open_link_and_get_code(token)

    post confirmation_path, params: { token: token, confirmation_code: code,
                                      password: "password1234",
                                      password_confirmation: "different1234" }
    expect(user.reload.confirmed?).to be(false)
    expect(user.confirmation_code_attempts).to eq(0)

    post confirmation_path, params: { token: token, confirmation_code: code,
                                      password: "password1234",
                                      password_confirmation: "password1234" }
    expect(user.reload.confirmed?).to be(true)
  end
end

RSpec.describe "Confirmation link reissue" do
  it "reissues for unconfirmed users and invalidates the old link" do
    user = User.create!(email: "pending@example.com", name: "未認証", role: Role.admin_role)
    Users::ConfirmationLinkIssuer.call(user)
    old_token = ActionMailer::Base.deliveries.last.text_part.body.decoded[/token=([A-Za-z0-9\-_]+)/, 1]
    user.update!(confirmation_sent_at: 2.hours.ago)

    expect do
      post reissue_confirmation_user_path(user)
    end.to change { ActionMailer::Base.deliveries.size }.by(1)
    expect(response).to redirect_to(users_path)
    expect(user.reload.confirmation_sent_at).to be > 1.minute.ago
    expect(User.find_by_confirmation_token(old_token)).to be_nil
    log = AuditLog.where(feature: "users", action: "reissue_confirmation").last
    expect(log).to be_present
    expect(log.result).to eq("success")
  end

  it "rejects reissue for confirmed users" do
    admin = User.find_by!(email: "admin@example.com")
    expect do
      post reissue_confirmation_user_path(admin)
    end.not_to change { ActionMailer::Base.deliveries.size }
    expect(response).to redirect_to(users_path)
  end
end

RSpec.describe "User confirmations (invalid inputs)", :unauthenticated do
  it "rejects blank and unknown tokens on show, resend and create" do
    get confirmation_path
    expect(inertia_props["valid"]).to be(false)

    post resend_confirmation_code_path, params: { token: "unknown-token" }
    expect(inertia_props["valid"]).to be(false)

    post confirmation_path, params: { token: "unknown-token", confirmation_code: "123456",
                                      password: "password1234",
                                      password_confirmation: "password1234" }
    expect(inertia_props["valid"]).to be(false)
    log = AuditLog.where(feature: "users", action: "confirm_account").last
    expect(log.result).to eq("failure")
  end

  it "rejects blank and too long passwords without consuming the code" do
    user = User.create!(email: "pwcheck@example.com", name: "確認", role: Role.admin_role)
    Users::ConfirmationLinkIssuer.call(user)
    token = ActionMailer::Base.deliveries.last.text_part.body.decoded[/token=([A-Za-z0-9\-_]+)/, 1]
    get confirmation_path(token: token)
    code = ActionMailer::Base.deliveries.last.text_part.body.decoded[/\b(\d{6})\b/, 1]

    post confirmation_path, params: { token: token, confirmation_code: code, password: "",
                                      password_confirmation: "" }
    expect(user.reload.confirmed?).to be(false)

    long = "a" * 73
    post confirmation_path, params: { token: token, confirmation_code: code, password: long,
                                      password_confirmation: long }
    expect(user.reload.confirmed?).to be(false)
    expect(user.confirmation_code_attempts).to eq(0)
  end
end

RSpec.describe "Users email change and password handling" do
  it "reissues the confirmation link when an unconfirmed user's email changes" do
    user = User.create!(email: "before@example.com", name: "変更前", role: Role.admin_role)
    Users::ConfirmationLinkIssuer.call(user)
    old_token = ActionMailer::Base.deliveries.last.text_part.body.decoded[/token=([A-Za-z0-9\-_]+)/, 1]

    expect do
      patch user_path(user), params: { user: { email: "after@example.com", name: "変更後",
                                               role_id: user.role_id, active: true,
                                               password: "password1234",
                                               password_confirmation: "password1234" } }
    end.to change { ActionMailer::Base.deliveries.size }.by(1)
    expect(ActionMailer::Base.deliveries.last.to).to eq(%w[after@example.com])
    expect(User.find_by_confirmation_token(old_token)).to be_nil
    # 管理者は未認証ユーザーのパスワードを設定できない
    expect(user.reload.password_digest).to be_nil
  end

  it "lets an admin change a confirmed user's password only when entered" do
    user = create_user_with_screens(%w[orders], email: "pwchange@example.com",
                                    role_name: "パスワード変更ロール")
    patch user_path(user), params: { user: { email: user.email, name: user.name,
                                             role_id: user.role_id, active: true,
                                             password: "newpassword1234",
                                             password_confirmation: "newpassword1234" } }
    expect(response).to redirect_to(users_path)
    expect(User.authenticate(user.email, "newpassword1234")).to be_present
  end
end

RSpec.describe "Confirmation code resend limits", :unauthenticated do
  let(:user) do
    User.create!(email: "limited@example.com", name: "制限対象", role: Role.admin_role)
  end

  def issue_link
    Users::ConfirmationLinkIssuer.call(user)
    ActionMailer::Base.deliveries.last.text_part.body.decoded[/token=([A-Za-z0-9\-_]+)/, 1]
  end

  def last_code
    ActionMailer::Base.deliveries.last.text_part.body.decoded[/\b(\d{6})\b/, 1]
  end

  def confirm_with(token, code)
    post confirmation_path, params: { token: token, confirmation_code: code,
                                      password: "password1234",
                                      password_confirmation: "password1234" }
  end

  it "does not reissue a still-valid code when the link is opened again" do
    token = issue_link
    get confirmation_path(token: token)
    code = last_code

    expect do
      get confirmation_path(token: token)
    end.not_to change { ActionMailer::Base.deliveries.size }
    expect(user.reload.confirmation_code_issue_count).to eq(1)

    confirm_with(token, code)
    expect(user.reload.confirmed?).to be(true)
  end

  it "blocks resending during the cooldown and keeps the current code valid" do
    token = issue_link
    get confirmation_path(token: token)
    code = last_code

    expect do
      post resend_confirmation_code_path, params: { token: token }
    end.not_to change { ActionMailer::Base.deliveries.size }
    expect(inertia_props.dig("errors", "base")).to include("待ってから")

    confirm_with(token, code)
    expect(user.reload.confirmed?).to be(true)
  end

  it "resends after the cooldown and invalidates the previous code" do
    token = issue_link
    get confirmation_path(token: token)
    old_code = last_code
    user.update!(confirmation_code_sent_at: 31.seconds.ago)

    post resend_confirmation_code_path, params: { token: token }
    new_code = last_code
    expect(inertia_props["notice"]).to eq("確認コードを再送しました")

    confirm_with(token, old_code) if old_code != new_code
    expect(user.reload.confirmed?).to be(false)
    confirm_with(token, new_code)
    expect(user.reload.confirmed?).to be(true)
  end

  it "stops issuing codes once the per-link issue limit is reached" do
    token = issue_link
    user.update!(confirmation_code_issue_count: User::CONFIRMATION_CODE_MAX_ISSUES,
                 confirmation_code_sent_at: 61.seconds.ago)

    expect do
      post resend_confirmation_code_path, params: { token: token }
    end.not_to change { ActionMailer::Base.deliveries.size }
    expect(inertia_props.dig("errors", "base")).to include("発行上限")
  end

  it "accumulates failed attempts across resends instead of resetting them" do
    token = issue_link
    get confirmation_path(token: token)
    code = last_code
    wrong = code == "000000" ? "000001" : "000000"
    4.times { confirm_with(token, wrong) }
    expect(user.reload.confirmation_code_total_attempts).to eq(4)

    user.update!(confirmation_code_sent_at: 31.seconds.ago)
    post resend_confirmation_code_path, params: { token: token }
    new_code = last_code
    new_wrong = new_code == "000000" ? "000001" : "000000"
    confirm_with(token, new_wrong)

    user.reload
    expect(user.confirmation_code_attempts).to eq(1)
    expect(user.confirmation_code_total_attempts).to eq(5)
  end

  it "rejects even the correct code once the cumulative failure limit is reached" do
    token = issue_link
    user.update!(confirmation_code_total_attempts: User::CONFIRMATION_CODE_MAX_TOTAL_ATTEMPTS - 1)
    get confirmation_path(token: token)
    code = last_code
    wrong = code == "000000" ? "000001" : "000000"

    confirm_with(token, wrong)
    expect(user.reload.confirmation_code_total_attempts)
      .to eq(User::CONFIRMATION_CODE_MAX_TOTAL_ATTEMPTS)

    confirm_with(token, code)
    expect(user.reload.confirmed?).to be(false)

    user.update!(confirmation_code_sent_at: 61.seconds.ago)
    expect do
      post resend_confirmation_code_path, params: { token: token }
    end.not_to change { ActionMailer::Base.deliveries.size }
    expect(inertia_props.dig("errors", "base")).to include("発行上限")
  end

  it "filters the confirmation code parameter from logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    filtered = filter.filter("confirmation_code" => "123456", "code" => "SKU-1")
    expect(filtered["confirmation_code"]).to eq("[FILTERED]")
    expect(filtered["code"]).to eq("SKU-1")
  end
end

RSpec.describe "Confirmation mail delivery failures" do
  it "registers the user and asks for reissue when the link mail fails" do
    allow(UserMailer).to receive(:confirmation_link).and_raise(StandardError, "smtp down")

    post users_path, params: { email: "mailfail@example.com", name: "送信失敗",
                               role_id: Role.admin_role.id, active: true }

    expect(response).to redirect_to(users_path)
    expect(flash[:alert]).to include("認証リンク再発行")
    user = User.find_by(email: "mailfail@example.com")
    expect(user).to be_present
    expect(user.confirmation_token_digest).to be_nil
    log = AuditLog.where(feature: "users", action: "issue_confirmation").last
    expect(log.result).to eq("failure")

    # 復旧後は再発行で送り直せる（再登録は不要）
    allow(UserMailer).to receive(:confirmation_link).and_call_original
    expect do
      post reissue_confirmation_user_path(user)
    end.to change { ActionMailer::Base.deliveries.size }.by(1)
    expect(flash[:notice]).to include("再送しました")
  end

  it "keeps the old link valid when reissue mail fails" do
    user = User.create!(email: "keepold@example.com", name: "旧リンク", role: Role.admin_role)
    Users::ConfirmationLinkIssuer.call(user)
    old_token = ActionMailer::Base.deliveries.last.text_part.body.decoded[/token=([A-Za-z0-9\-_]+)/, 1]
    allow(UserMailer).to receive(:confirmation_link).and_raise(StandardError, "smtp down")

    post reissue_confirmation_user_path(user)

    expect(response).to redirect_to(users_path)
    expect(flash[:alert]).to include("古いリンクはそのまま使えます")
    expect(User.find_by_confirmation_token(old_token)).to eq(user)
  end
end

RSpec.describe "Confirmation code delivery failures", :unauthenticated do
  it "shows an error and does not consume the issue count when the code mail fails" do
    user = User.create!(email: "codefail@example.com", name: "コード失敗", role: Role.admin_role)
    Users::ConfirmationLinkIssuer.call(user)
    token = ActionMailer::Base.deliveries.last.text_part.body.decoded[/token=([A-Za-z0-9\-_]+)/, 1]
    allow(UserMailer).to receive(:confirmation_code).and_raise(StandardError, "smtp down")

    get confirmation_path(token: token)

    expect(inertia_props["valid"]).to be(true)
    expect(inertia_props.dig("errors", "base")).to include("送信に失敗しました")
    expect(user.reload.confirmation_code_issue_count).to eq(0)
    expect(user.confirmation_code_digest).to be_nil
    log = AuditLog.where(feature: "users", action: "issue_confirmation_code").last
    expect(log.result).to eq("failure")

    # 復旧後は再送できる
    allow(UserMailer).to receive(:confirmation_code).and_call_original
    expect do
      post resend_confirmation_code_path, params: { token: token }
    end.to change { ActionMailer::Base.deliveries.size }.by(1)
    expect(inertia_props["notice"]).to eq("確認コードを再送しました")
  end
end
