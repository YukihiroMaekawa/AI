# frozen_string_literal: true

require "rails_helper"

RSpec.describe Users::DisconnectCableConnections do
  let(:user) { instance_double(User, id: 1) }
  let(:remote_connection) { instance_double(ActionCable::RemoteConnections::RemoteConnection) }
  let(:remote_connections) { instance_double(ActionCable::RemoteConnections) }
  let(:server) { instance_double(ActionCable::Server::Base) }

  it "disconnects every cable connection of the user" do
    expect(server).to receive(:remote_connections).and_return(remote_connections)
    expect(remote_connections).to receive(:where).with(current_user: user)
                                                  .and_return(remote_connection)
    expect(remote_connection).to receive(:disconnect)

    described_class.call(user, server: server)
  end

  it "does nothing without a user" do
    expect(server).not_to receive(:remote_connections)

    described_class.call(nil, server: server)
  end

  it "does not raise when disconnecting fails" do
    allow(server).to receive(:remote_connections)
      .and_raise(Redis::CannotConnectError, "down")
    expect(Rails.logger).to receive(:error).with(/Action Cable接続の切断に失敗しました/)

    expect { described_class.call(user, server: server) }.not_to raise_error
  end
end
