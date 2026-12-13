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
  # - Object#blank?（BoxCapacity / CarrierTracking）
  # - Time.zone（SlipNumber の既定日付。config.time_zone と同じ Tokyo）
  # - ERB::Util.url_encode（CarrierTracking）
  require "active_support"
  require "active_support/core_ext/object/blank"
  require "active_support/time"
  require "erb"
  Time.zone = "Tokyo"

  # ユニット層で検証する純粋ロジック。追加したらここにも足す。
  %w[
    box_capacity
    slip_number
    lot_number
    carrier_tracking
    qr_code_svg
    tax_calculator
    order_amount
    webhook_event_catalog
    webhook_url_guard
  ].each do |name|
    require File.expand_path("../../app/services/#{name}.rb", __dir__)
  end
end
