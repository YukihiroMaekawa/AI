# frozen_string_literal: true

# GoodJob cron の定期取り込み入口。未設定時は例外にして成功扱いにしない。
class PaymentImportScheduleJob < ApplicationJob
  queue_as :default

  class_attribute :storage_client_class, default: Payments::ImportStorageClient

  def perform
    Payments::ScheduleImports.call(client: self.class.storage_client_class.new)
  end
end
