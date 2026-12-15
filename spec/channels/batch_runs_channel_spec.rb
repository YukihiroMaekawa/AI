# frozen_string_literal: true

require "rails_helper"

RSpec.describe BatchRunsChannel, type: :channel do
  def user_with_screens(screen_keys)
    role = Role.create!(name: "担当者#{screen_keys.join('-')}")
    role.replace_permissions!(screen_keys.to_h { |key| [ key, ScreenCatalog.operation_keys ] })
    User.create!(email: "staff-#{screen_keys.join('-')}@example.com", name: "担当者", role: role, confirmed_at: Time.current,
                 password: "password1234", password_confirmation: "password1234")
  end

  it "subscribes and streams batch run updates for a user with batch_runs permission" do
    stub_connection current_user: user_with_screens(%w[batch_runs])

    subscribe

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from("batch_runs")
  end

  it "rejects a user without batch_runs permission" do
    stub_connection current_user: user_with_screens(%w[orders])

    subscribe

    expect(subscription).to be_rejected
  end
end
