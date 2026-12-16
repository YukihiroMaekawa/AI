# frozen_string_literal: true

# 賞味期限が近いロットと期限切れロットの一覧。
# 対象判定・並び順はダッシュボードの期限接近アラート（Stock.expiry_alerts）と共有する
class AiAssistant::Tools::ExpiringStock < AiAssistant::Tools::Base
  def self.definition
    {
      name: "expiring_stock",
      description: "賞味期限が近いロットと期限切れロットの一覧",
      parameters: {
        type: "OBJECT",
        properties: {
          within_days: {
            type: "INTEGER",
            description: "何日以内に期限が来るロットまで含めるか（既定#{Stock::EXPIRY_ALERT_DAYS}日）"
          }
        }
      }
    }
  end

  def call
    days = args["within_days"].to_i
    days = Stock::EXPIRY_ALERT_DAYS unless days.positive?
    stocks = Stock.expiry_alerts(within_days: days).limit(LIMIT)
    {
      within_days: days,
      lots: stocks.map do |stock|
        {
          sku: stock.product_variant.sku, product_name: stock.product_variant.product_name,
          lot_number: stock.lot_number, expiry_date: stock.expiry_date.iso8601,
          quantity: stock.quantity, expired_quantity: stock.expired_quantity,
          warehouse_code: stock.shelf.location.warehouse.code,
          shelf_code: stock.shelf.code,
          expired: stock.expired?
        }
      end
    }
  end
end
