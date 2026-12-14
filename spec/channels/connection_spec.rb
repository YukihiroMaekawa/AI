# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationCable::Connection, type: :channel do
  it "connects a logged-in user via the signed cookie" do
    user = User.create!(email: "cableuser@example.com", name: "担当者", role: Role.admin_role, confirmed_at: Time.current,
                        password: "password1234", password_confirmation: "password1234")
    cookies.signed[:user_id] = user.id
    cookies.signed[:password_stamp] = user.password_stamp

    connect "/cable"

    expect(connection.current_user).to eq(user)
  end

  it "rejects a connection issued before a password change" do
    user = User.create!(email: "cablechanged@example.com", name: "担当者", role: Role.admin_role,
                        confirmed_at: Time.current, password: "password1234",
                        password_confirmation: "password1234")
    cookies.signed[:user_id] = user.id
    cookies.signed[:password_stamp] = user.password_stamp
    user.update!(password: "changed-password1234",
                 password_confirmation: "changed-password1234")

    expect { connect "/cable" }.to have_rejected_connection
  end

  it "rejects a connection without a login cookie" do
    expect { connect "/cable" }.to have_rejected_connection
  end

  it "rejects an inactive user" do
    user = User.create!(email: "inactiveuser@example.com", name: "担当者", role: Role.admin_role, confirmed_at: Time.current,
                        active: false, password: "password1234",
                        password_confirmation: "password1234")
    cookies.signed[:user_id] = user.id
    cookies.signed[:password_stamp] = user.password_stamp

    expect { connect "/cable" }.to have_rejected_connection
  end
end
