# frozen_string_literal: true

# AIアシスタント照会ツールの基底クラス。
# 各ツールは definition（Gemini へ渡す functionDeclaration）と
# call（照会の実行。結果は Hash で返す）を実装し、
# AiAssistant::Tools::TOOLS に登録する。読み取り専用で、書き込みはしない。
class AiAssistant::Tools::Base
  # 結果の件数上限（LLM へ渡す量を抑える）
  LIMIT = 20

  def initialize(args, user: nil, **)
    @args = args
    @user = user
  end

  private

  attr_reader :args, :user

  # ステータス引数の説明文。モデル側のラベル定義（STATUSES）を
  # そのまま使うことで、説明と実態がずれないようにする
  def self.status_description(statuses)
    statuses.map { |value, label| "#{value}=#{label}" }.join(", ")
  end
  private_class_method :status_description

  # ステータス絞り込みの検証。不正な値は黙って無視せず
  # error を返し、LLM が指定し直せるようにする（nil なら問題なし）
  def invalid_status_error(status, statuses)
    return nil if status.blank? || statuses.key?(status)

    { error: "不正なステータスです: #{status}（指定できる値: #{statuses.keys.join(', ')}）" }
  end

  def escape_like(keyword)
    keyword.to_s.gsub(/[\\%_]/) { |char| "\\#{char}" }
  end

  def order_summary(order)
    {
      order_number: order.order_number,
      customer_code: order.customer&.code,
      customer_name: order.customer&.name,
      used_points: order.used_points,
      earned_points: order.earned_points,
      recipient_name: order.recipient_name,
      delivery_date: order.delivery_date&.iso8601,
      status_label: order.status_label,
      # 合計金額（税込、円）。価格未設定の明細を含む注文では nil
      discount_total: order.discount_total,
      point_discount_amount: order.point_discount_amount,
      total_amount: order.total_amount,
      lines: order.order_lines.map do |line|
        { sales_code: line.product_variant.sales_code, quantity: line.quantity }
      end
    }
  end
end
