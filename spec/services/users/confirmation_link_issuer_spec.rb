# frozen_string_literal: true

require "rails_helper"

# 認証リンク発行の排他テスト。
# 認証完了と再発行が同時に来ても、認証済みユーザーへリンクが
# 復活しないことを確認する。スレッドから互いのコミットが見える
# 必要があるため、トランザクションフィクスチャは使わず後片付けする。
RSpec.describe Users::ConfirmationLinkIssuer do
  self.use_transactional_tests = false

  before do
    @suffix = SecureRandom.hex(4).downcase
    ActionMailer::Base.deliveries.clear
  end

  after do
    user_ids = User.where("email LIKE ?", "conc-#{@suffix}-%@example.com").ids
    AiConversation.where(user_id: user_ids).delete_all
    User.where(id: user_ids).delete_all
    ActionMailer::Base.deliveries.clear
  end

  def create_unconfirmed_user(tag)
    User.create!(email: "conc-#{@suffix}-#{tag}@example.com",
                 name: "未認証", role: Role.admin_role)
  end

  it "does not issue a link to a user confirmed after the instance was loaded" do
    user = create_unconfirmed_user("stale")
    stale = User.find(user.id)
    user.update!(confirmed_at: Time.current, password: "password1234",
                 password_confirmation: "password1234")

    result = nil
    expect { result = described_class.call(stale, reissue: true) }
      .not_to change { ActionMailer::Base.deliveries.size }

    expect(result).to be_already_confirmed
    expect(user.reload.confirmation_token_digest).to be_nil
  end

  it "does not revive a link when confirmation and reissue run concurrently" do
    user = create_unconfirmed_user("race")
    token = described_class.call(user).token
    Users::ConfirmationCodeIssuer.call(user)
    code = ActionMailer::Base.deliveries.last.text_part.body.decoded[/\b(\d{6})\b/, 1]
    ActionMailer::Base.deliveries.clear

    ready = Queue.new
    go = Queue.new
    operations = [
      lambda {
        Users::AccountConfirmer.call(token: token, code: code,
                                     password: "password1234",
                                     password_confirmation: "password1234").success?
      },
      -> { described_class.call(User.find(user.id), reissue: true).delivered? }
    ]
    threads = operations.map do |operation|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          ready << true
          go.pop
          operation.call
        end
      end
    end
    2.times { ready.pop }
    2.times { go << true }
    confirmed, reissued = threads.map(&:value)

    # 認証完了と再発行の両方が成功することはない
    expect([ confirmed, reissued ].count(true)).to eq(1)
    user.reload
    if confirmed
      expect(user.confirmed?).to be(true)
      expect(user.confirmation_token_digest).to be_nil
    else
      expect(user.confirmed?).to be(false)
      expect(User.find_by_confirmation_token(token)).to be_nil
      expect(user.confirmation_token_digest).to be_present
    end
  end
end
