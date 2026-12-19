# frozen_string_literal: true

# AI異常検知の検知側。直近7日とその前7日を比べて、件数が急増した
# 項目（決済失敗・欠品・返品・問い合わせ・Webhook送信失敗・
# バッチ失敗・在庫廃棄）を異常として返す。判定と集計はすべて
# サーバー側で確定させ、AI（AnomalyExplainer）は原因候補の
# 説明だけを担う。対応する画面の権限が無い項目は出さない
# （能動通知 Alerts と同じ線引き）。
class AiAssistant::AnomalyDetector
  WINDOW_DAYS = 7
  # 直近件数がこの件数以上で、前期間の2倍以上のとき異常とする
  MIN_RECENT_COUNT = 3
  GROWTH_RATIO = 2
  BREAKDOWN_LIMIT = 5

  def self.call(user:, reference_time: Time.current)
    new(user: user, reference_time: reference_time).call
  end

  def initialize(user:, reference_time:)
    @user = user
    @reference_time = reference_time
  end

  def call
    [
      anomaly_if("orders") { payment_failures },
      anomaly_if("shortage_simulations") { shortage },
      anomaly_if("shipment_returns") { returns },
      anomaly_if("inquiries") { inquiries },
      anomaly_if("webhooks") { webhook_failures },
      anomaly_if("batch_runs") { batch_failures },
      anomaly_if("stocks") { stock_disposals }
    ].compact
  end

  private

  def anomaly_if(screen_key)
    yield if @user&.can_access?(screen_key)
  end

  def recent_range
    (@reference_time - WINDOW_DAYS.days)..@reference_time
  end

  def previous_range
    (@reference_time - (WINDOW_DAYS * 2).days)...(@reference_time - WINDOW_DAYS.days)
  end

  # 急増判定の正。直近が最低件数に届き、前期間の GROWTH_RATIO 倍以上
  def surging?(recent_count, previous_count)
    return false if recent_count < MIN_RECENT_COUNT

    recent_count >= previous_count * GROWTH_RATIO
  end

  def build(kind:, recent_count:, previous_count:, breakdown:, detail: nil)
    return nil unless surging?(recent_count, previous_count)

    {
      kind: kind,
      title: AiAnomalyExplanation::KINDS.fetch(kind),
      recent_count: recent_count,
      previous_count: previous_count,
      window_days: WINDOW_DAYS,
      breakdown: breakdown,
      detail: detail
    }
  end

  def breakdown_from(counts)
    counts.sort_by { |_label, count| -count }
          .first(BREAKDOWN_LIMIT)
          .map { |label, count| { label: label.to_s.presence || "（未記録）", count: count } }
  end

  def payment_failures
    scope = CardPaymentHistory.where(kind: "charge", status: "failed")
    recent = scope.where(created_at: recent_range)
    build(
      kind: "payment_failures",
      recent_count: recent.count,
      previous_count: scope.where(created_at: previous_range).count,
      breakdown: breakdown_from(recent.group(:message).count)
    )
  end

  # 欠品はシミュレーション実行ごとの件数で比べる（最新実行と前回実行）
  def shortage
    runs = ShortageSimulationRun.order(executed_at: :desc, id: :desc).limit(2).to_a
    latest = runs.first
    return nil unless latest

    previous_count = runs.second&.shortage_count || 0
    build(
      kind: "shortage",
      recent_count: latest.shortage_count,
      previous_count: previous_count,
      breakdown: shortage_breakdown(latest),
      detail: "最新実行 #{latest.executed_at.strftime('%m/%d %H:%M')}" \
              "（前回 #{previous_count}件）"
    )
  end

  def shortage_breakdown(run)
    counts = Hash.new(0)
    run.results.find_each do |result|
      Array(result.shortages).each do |shortage|
        counts[shortage["product_name"] || shortage["sales_code"]] += 1
      end
    end
    breakdown_from(counts)
  end

  def returns
    recent = ShipmentReturn.where(created_at: recent_range)
    build(
      kind: "returns",
      recent_count: recent.count,
      previous_count: ShipmentReturn.where(created_at: previous_range).count,
      breakdown: breakdown_from(
        recent.joins(:return_reason).group("return_reasons.name").count
      )
    )
  end

  def inquiries
    recent = Inquiry.where(created_at: recent_range)
    labels = Inquiry::CATEGORIES
    build(
      kind: "inquiries",
      recent_count: recent.count,
      previous_count: Inquiry.where(created_at: previous_range).count,
      breakdown: breakdown_from(
        recent.group(:category).count.transform_keys { |key| labels.fetch(key, key) }
      )
    )
  end

  def webhook_failures
    scope = WebhookDelivery.where(status: "failed")
    recent = scope.where(created_at: recent_range)
    build(
      kind: "webhook_failures",
      recent_count: recent.count,
      previous_count: scope.where(created_at: previous_range).count,
      breakdown: breakdown_from(recent.group(:event).count)
    )
  end

  def batch_failures
    scope = BatchRun.where(status: "failed")
    recent = scope.where(created_at: recent_range)
    build(
      kind: "batch_failures",
      recent_count: recent.count,
      previous_count: scope.where(created_at: previous_range).count,
      breakdown: breakdown_from(
        recent.group(:kind).count.transform_keys { |key| BatchRun::KINDS.fetch(key, key) }
      )
    )
  end

  def stock_disposals
    recent = StockDisposal.where(created_at: recent_range)
    build(
      kind: "stock_disposals",
      recent_count: recent.count,
      previous_count: StockDisposal.where(created_at: previous_range).count,
      breakdown: breakdown_from(
        recent.joins(:disposal_reason).group("disposal_reasons.name").count
      ),
      detail: "直近の廃棄数量は合計#{recent.sum(:quantity)}点です"
    )
  end
end
