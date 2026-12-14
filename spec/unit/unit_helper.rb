# frozen_string_literal: true

# DB不要ユニット層（spec/unit）の共通セットアップ。
#
# rails_helper は読み込まず、Rails 本体も起動しない。入力から出力が決まる
# 純粋ロジック（計算・整形・定数定義）の spec だけをここに置き、
# `bundle exec rspec spec/unit` で DB なしに高速に回せるようにする
# （開発ルール12）。
#
# 全件実行時は先に rails_helper が読み込まれているため、その場合は
# Zeitwerk のオートロードに任せて、対象ファイルの二重読み込みを避ける。
unless defined?(Rails)
  # 対象サービスが使う ActiveSupport の最小限だけを読み込む。
  # - Object#blank?（Shipping::BoxCapacity / Shipping::CarrierTracking）
  # - Time.zone（Shipping::SlipNumber の既定日付。config.time_zone と同じ Tokyo）
  # - ERB::Util.url_encode（Shipping::CarrierTracking）
  require "active_support"
  require "active_support/core_ext/object/blank"
  require "active_support/time"
  require "erb"
  Time.zone = "Tokyo"

  # ドメイン名前空間は Zeitwerk が自動定義するが、単体読み込みでは
  # 先に定義しておかないと compact style のクラス定義が失敗する。
  module Shipping; end
  module Inventory; end
  module Orders; end
  module Webhooks; end
  module Payments; end

  # ユニット層で検証する純粋ロジック。追加したらここにも足す。
  %w[
    shipping/box_capacity
    shipping/slip_number
    inventory/lot_number
    shipping/carrier_tracking
    qr_code_svg
    tax_calculator
    orders/order_amount
    webhooks/event_catalog
    webhooks/url_guard
    payments/base58
    payments/solana_address
    payments/solana_transaction_builder
  ].each do |name|
    require File.expand_path("../../app/services/#{name}.rb", __dir__)
  end
end
