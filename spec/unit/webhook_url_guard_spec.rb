# frozen_string_literal: true

require_relative "unit_helper"

# SSRF 対策の判定そのものを、名前解決をスタブして検証する（実 DNS は引かない）。
RSpec.describe Webhooks::UrlGuard do
  # ホスト名 → 解決結果の一覧。載っていないホストは解決できないものとする。
  def guard_with(resolutions: {}, allow_private: false)
    resolver = ->(host) { resolutions.fetch(host, []) }
    described_class.new(resolver: resolver, allow_private: allow_private)
  end

  describe "#registration_block_reason" do
    it "allows a public hostname" do
      guard = guard_with(resolutions: { "example.com" => %w[93.184.216.34] })
      expect(guard.registration_block_reason("https://example.com/hook")).to be_nil
    end

    it "allows a hostname that does not resolve yet (delivery-time check stops it)" do
      guard = guard_with
      expect(guard.registration_block_reason("https://not-yet.example.com/hook")).to be_nil
    end

    it "allows a hostname when resolution itself fails" do
      guard = described_class.new(resolver: ->(_host) { raise Errno::EPERM }, allow_private: false)
      expect(guard.registration_block_reason("https://example.com/hook")).to be_nil
    end

    it "rejects private, loopback, link-local and other special-purpose IP literals" do
      guard = guard_with
      %w[
        http://127.0.0.1/hook
        http://10.0.0.5/hook
        http://172.16.0.5/hook
        http://192.168.1.5/hook
        http://169.254.169.254/latest/meta-data
        http://100.64.0.5/hook
        http://0.0.0.0/hook
        http://[::1]/hook
        http://[fd00::1]/hook
        http://[fe80::1]/hook
        http://[::ffff:127.0.0.1]/hook
      ].each do |url|
        expect(guard.registration_block_reason(url)).to be_present, "expected #{url} to be rejected"
      end
    end

    it "rejects numeric IPv4 notations that mean a private address" do
      guard = guard_with
      %w[
        http://2130706433/hook
        http://0x7f000001/hook
        http://0177.0.0.1/hook
        http://127.1/hook
      ].each do |url|
        expect(guard.registration_block_reason(url)).to be_present, "expected #{url} to be rejected"
      end
    end

    it "rejects localhost names without consulting DNS" do
      guard = guard_with(resolutions: { "localhost" => %w[93.184.216.34], "app.localhost" => %w[93.184.216.34] })
      expect(guard.registration_block_reason("http://localhost:3000/hook")).to be_present
      expect(guard.registration_block_reason("http://app.localhost/hook")).to be_present
    end

    it "rejects a hostname resolving to a private address" do
      guard = guard_with(resolutions: { "internal.example.com" => %w[192.168.1.10] })
      expect(guard.registration_block_reason("https://internal.example.com/hook")).to be_present
    end

    it "rejects a hostname resolving to a mix of public and private addresses" do
      guard = guard_with(resolutions: { "mixed.example.com" => %w[93.184.216.34 10.0.0.5] })
      expect(guard.registration_block_reason("https://mixed.example.com/hook")).to be_present
    end

    it "rejects a URL whose host cannot be read" do
      expect(guard_with.registration_block_reason("http://?hook")).to be_present
    end

    it "allows private addresses when allow_private is on (local development)" do
      guard = guard_with(allow_private: true)
      expect(guard.registration_block_reason("http://localhost:3000/hook")).to be_nil
      expect(guard.registration_block_reason("http://127.0.0.1:3000/hook")).to be_nil
    end
  end

  describe "#delivery_ip!" do
    it "returns the validated public IP, preferring IPv4" do
      guard = guard_with(resolutions: { "example.com" => [ "2606:2800:21f:cb07:6820:80da:af6b:8b2c", "93.184.216.34" ] })
      expect(guard.delivery_ip!("https://example.com/hook")).to eq("93.184.216.34")
    end

    it "returns a public IP literal as-is" do
      expect(guard_with.delivery_ip!("https://93.184.216.34/hook")).to eq("93.184.216.34")
    end

    it "raises for a hostname that now resolves to a private address (DNS rebinding)" do
      guard = guard_with(resolutions: { "example.com" => %w[127.0.0.1] })
      expect { guard.delivery_ip!("https://example.com/hook") }
        .to raise_error(Webhooks::UrlGuard::BlockedError, /内部アドレス/)
    end

    it "raises for private IP literals and localhost" do
      guard = guard_with
      expect { guard.delivery_ip!("http://169.254.169.254/latest/meta-data") }
        .to raise_error(Webhooks::UrlGuard::BlockedError)
      expect { guard.delivery_ip!("http://localhost:3000/hook") }
        .to raise_error(Webhooks::UrlGuard::BlockedError)
      expect { guard.delivery_ip!("http://2130706433/hook") }
        .to raise_error(Webhooks::UrlGuard::BlockedError)
    end

    it "raises when the hostname does not resolve" do
      expect { guard_with.delivery_ip!("https://gone.example.com/hook") }
        .to raise_error(Webhooks::UrlGuard::BlockedError, /名前解決/)
    end

    it "returns the private IP when allow_private is on" do
      guard = guard_with(resolutions: { "localhost" => %w[127.0.0.1] }, allow_private: true)
      expect(guard.delivery_ip!("http://localhost:3000/hook")).to eq("127.0.0.1")
    end
  end
end
