# frozen_string_literal: true

module ApplicationCable
  # 認証は行わない（画面・API ともに認証なしの前提）。
  class Connection < ActionCable::Connection::Base
  end
end
