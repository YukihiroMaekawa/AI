# frozen_string_literal: true

# 在庫下限数を下回っている商品（低在庫アラート）の一覧
class AiAssistant::Tools::LowStockAlerts < AiAssistant::Tools::Base
  def self.definition
    {
      name: "low_stock_alerts",
      description: "在庫下限数を下回っている商品（低在庫アラート）の一覧",
      parameters: { type: "OBJECT", properties: {} }
    }
  end

  def call
    {
      alerts: Product.low_stock_alerts(limit: LIMIT).map do |alert|
        {
          code: alert[:product].code, name: alert[:product].name,
          unallocated_quantity: alert[:unallocated_quantity],
          low_stock_threshold: alert[:product].low_stock_threshold
        }
      end
    }
  end
end
