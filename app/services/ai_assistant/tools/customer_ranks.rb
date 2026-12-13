# frozen_string_literal: true

# 顧客ランクの分布と上位顧客（累計購入金額順。住所・電話・メールは含めない）。
# ランク判定は Customers::CustomerRank（SSoT）に委ねる。
class AiAssistant::Tools::CustomerRanks < AiAssistant::Tools::Base
  def self.definition
    {
      name: "customer_ranks",
      description: "顧客ランク（5段階・累計購入金額で自動判定）の分布と、" \
                   "累計購入金額の多い顧客の一覧（ランク・還元率つき）",
      parameters: { type: "OBJECT", properties: {} }
    }
  end

  def call
    customers = Customer.select(:id, :code, :name, :point_balance).to_a
    infos = Customers::CustomerRank.infos_for(customers)
    ranked = customers.map { |customer| [ customer, infos[customer.id] ] }
                      .sort_by { |_customer, info| -info[:cumulative_purchase_amount] }
    distribution = Customers::CustomerRank::TIERS.map do |tier|
      { rank: tier[:rank], point_rate_percent: tier[:point_rate_percent],
        customers_count: ranked.count { |_c, info| info[:rank] == tier[:rank] } }
    end
    {
      customer_count: customers.size,
      distribution: distribution,
      top_customers: ranked.first(LIMIT).map { |customer, info| summary(customer, info) },
      chart: {
        type: "bar", title: "顧客ランク分布", unit: "人",
        labels: distribution.map { |row| "ランク#{row[:rank]}" },
        values: distribution.map { |row| row[:customers_count] }
      }
    }
  end

  private

  def summary(customer, info)
    {
      code: customer.code, name: customer.name, rank: info[:rank],
      point_rate_percent: info[:point_rate_percent],
      cumulative_purchase_amount: info[:cumulative_purchase_amount],
      point_balance: customer.point_balance
    }
  end
end
