# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationCable::Connection, type: :channel do
  def create_user(email: "cableuser@example.com", active: true, confirmed: true)
    attrs = { email: email, name: "担当者", role: Role.admin_role, active: active }
    if confirmed
      attrs.merge!(confirmed_at: Time.current, password: "password1234",
                   password_confirmation: "password1234")
    end
    User.create!(attrs)
  end

  def set_login_cookies(user, signed_in_at: Time.current.to_i)
    cookies.signed[:user_id] = user.id
    cookies.signed[:password_stamp] = user.password_stamp
    cookies.signed[:signed_in_at] = signed_in_at
  end

  it "connects a logged-in user via the signed cookie" do
    user = create_user
    set_login_cookies(user)

    connect "/cable"

    expect(connection.current_user).to eq(user)
  end

  it "connects within 12 hours of login" do
    user = create_user
    set_login_cookies(user, signed_in_at: (11.hours + 59.minutes).ago.to_i)

    connect "/cable"

    expect(connection.current_user).to eq(user)
  end

  it "rejects a connection once 12 hours have passed since login" do
    user = create_user
    set_login_cookies(user, signed_in_at: 12.hours.ago.to_i)

    expect { connect "/cable" }.to have_rejected_connection
  end

  it "rejects a copied cookie reused long after login" do
    user = create_user
    set_login_cookies(user, signed_in_at: 3.days.ago.to_i)

    expect { connect "/cable" }.to have_rejected_connection
  end

  it "rejects a cookie without a login time" do
    user = create_user
    cookies.signed[:user_id] = user.id
    cookies.signed[:password_stamp] = user.password_stamp

    expect { connect "/cable" }.to have_rejected_connection
  end

  it "rejects a cookie with a future login time" do
    user = create_user
    set_login_cookies(user, signed_in_at: 1.hour.from_now.to_i)

    expect { connect "/cable" }.to have_rejected_connection
  end

  it "rejects a connection issued before a password change" do
    user = create_user(email: "cablechanged@example.com")
    set_login_cookies(user)
    user.update!(password: "changed-password1234",
                 password_confirmation: "changed-password1234")

    expect { connect "/cable" }.to have_rejected_connection
  end

  it "rejects a connection without a login cookie" do
    expect { connect "/cable" }.to have_rejected_connection
  end

  it "rejects an inactive user" do
    user = create_user(email: "inactiveuser@example.com", active: false)
    set_login_cookies(user)

    expect { connect "/cable" }.to have_rejected_connection
  end

  it "rejects an unconfirmed user" do
    user = create_user(email: "unconfirmeduser@example.com", confirmed: false)
    set_login_cookies(user)

    expect { connect "/cable" }.to have_rejected_connection
  end
end
