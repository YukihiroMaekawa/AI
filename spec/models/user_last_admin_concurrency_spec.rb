# frozen_string_literal: true

require "rails_helper"

# 最後の管理者ガードの並行実行テスト。
# 管理者2人が同時に互いを無効化・降格・削除しても、管理者が
# 0人にならないことを確認する。スレッドから互いのコミットが
# 見える必要があるため、トランザクションフィクスチャは使わず後片付けする。
RSpec.describe "last admin guard under concurrency" do
  self.use_transactional_tests = false

  before { @suffix = SecureRandom.hex(4).downcase }

  after do
    user_ids = User.where("email LIKE ?", "conc-#{@suffix}-%@example.com").ids
    AiConversation.where(user_id: user_ids).delete_all
    User.where(id: user_ids).delete_all
    role_ids = Role.where("name LIKE ?", "conc-#{@suffix}-%").ids
    RolePermission.where(role_id: role_ids).delete_all
    Role.where(id: role_ids).delete_all
  end

  def run_concurrently(operations)
    ready = Queue.new
    go = Queue.new
    threads = operations.map do |operation|
      Thread.new do
        ActiveRecord::Base.connection_pool.with_connection do
          ready << true
          go.pop
          begin
            [ :ok, operation.call ]
          rescue StandardError => e
            [ :error, e.class ]
          end
        end
      end
    end
    operations.size.times { ready.pop }
    operations.size.times { go << true }
    threads.map(&:value)
  end

  def create_admin_pair(tag)
    %w[a b].map do |side|
      User.create!(email: "conc-#{@suffix}-#{tag}-#{side}@example.com",
                   name: "管理者#{side}", role: Role.admin_role,
                   confirmed_at: Time.current,
                   password: "password1234", password_confirmation: "password1234")
    end
  end

  def loginable_admin_count(tag)
    User.active.confirmed.joins(:role)
        .where(roles: { admin: true })
        .where("users.email LIKE ?", "conc-#{@suffix}-#{tag}-%@example.com")
        .count
  end

  it "keeps one admin when two admins deactivate each other concurrently" do
    admin_a, admin_b = create_admin_pair("deactivate")

    results = run_concurrently([
      -> { User.find(admin_a.id).update(active: false) },
      -> { User.find(admin_b.id).update(active: false) }
    ])

    expect(results.map(&:first)).to all(eq(:ok))
    expect(results.map(&:last)).to contain_exactly(true, false)
    expect(loginable_admin_count("deactivate")).to eq(1)
  end

  it "keeps one admin when two admins demote each other concurrently" do
    admin_a, admin_b = create_admin_pair("demote")
    custom = Role.create!(name: "conc-#{@suffix}-staff")

    results = run_concurrently([
      -> { User.find(admin_a.id).update(role: custom) },
      -> { User.find(admin_b.id).update(role: custom) }
    ])

    expect(results.map(&:first)).to all(eq(:ok))
    expect(results.map(&:last)).to contain_exactly(true, false)
    expect(loginable_admin_count("demote")).to eq(1)
  end

  it "keeps one admin when two admins delete each other concurrently" do
    admin_a, admin_b = create_admin_pair("destroy")

    results = run_concurrently([
      -> { User.find(admin_a.id).destroy },
      -> { User.find(admin_b.id).destroy }
    ])

    expect(results.map(&:first)).to all(eq(:ok))
    expect(results.map(&:last).count { |result| result == false }).to eq(1)
    expect(loginable_admin_count("destroy")).to eq(1)
  end
end
