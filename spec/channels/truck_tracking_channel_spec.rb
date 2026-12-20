# frozen_string_literal: true

require "rails_helper"

RSpec.describe TruckTrackingChannel, type: :channel do
  def user_with_screen(screen_key)
    role = Role.create!(name: "運行管理チャンネル担当者")
    role.replace_permissions!(screen_key => ScreenCatalog.operation_keys)
    User.create!(email: "tracking-#{screen_key}@example.com", name: "運行管理担当者", role: role,
                 confirmed_at: Time.current, password: "password1234",
                 password_confirmation: "password1234")
  end

  it "streams location updates to users with tracking read access" do
    stub_connection current_user: user_with_screen("truck_tracking")

    subscribe

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from(described_class::STREAM)
  end

  it "rejects users without tracking read access" do
    stub_connection current_user: user_with_screen("trucks")

    subscribe

    expect(subscription).to be_rejected
  end
end
