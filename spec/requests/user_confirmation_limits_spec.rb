# frozen_string_literal: true

require "rails_helper"

# 確認コードの再送制限（クールダウン・発行上限・失敗回数）とメール送信失敗。
# アカウント認証の本体は user_confirmations_spec.rb。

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
