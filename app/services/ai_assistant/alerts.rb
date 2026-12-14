# frozen_string_literal: true

# AIアシスタント画面の能動通知。質問を待たずに、欠品・低在庫・
# 賞味期限接近・遅延注文・ポイント失効接近を先に知らせる。
# 判定は既存モデル・サービスの定義を再利用し、ここでは集約だけ行う。
# 対応する画面の権限が無い通知は出さない（照会ツールと同じ線引き）。
class AiAssistant::Alerts
  # 通知1件: severity（red/yellow）・title・detail・suggested_question
  def self.call(user)
    new(user).call
  end

  def initialize(user)
    @user = user
  end

  def call
    [
      alert_if("shortage_simulations") { shortage_alert },
      alert_if("orders") { overdue_alert },
      alert_if("stocks") { expiring_alert },
      alert_if("stocks") { low_stock_alert },
      alert_if("customers") { point_expiry_alert }
    ].compact
  end

  private

  def alert_if(screen_key)
    yield if @user&.can_access?(screen_key)
  end

  def shortage_alert
    run = ShortageSimulationRun.recent.first
    return nil unless run&.shortage_count&.positive?

    alert("red", "欠品の恐れがある注文が#{run.shortage_count}件あります",
          "最新の欠品シミュレーション（#{run.executed_at.strftime('%m/%d %H:%M')}）の結果です",
          "欠品しそうな注文を教えて")
  end

  def overdue_alert
    count = Order.overdue.count
    return nil unless count.positive?

    alert("red", "配送予定日を過ぎた注文が#{count}件あります", nil,
          "遅延している注文を教えて")
  end

  def expiring_alert
    count = Stock.expiry_alerts.count
    return nil unless count.positive?

    alert("yellow", "賞味期限が近い・切れたロットが#{count}件あります", nil,
          "賞味期限が近いロットは？")
  end

  def low_stock_alert
    count = Product.low_stock_alerts_count
    return nil unless count.positive?

    alert("yellow", "在庫下限数を下回る商品が#{count}件あります", nil,
          "在庫が少ない商品は？")
  end

  def point_expiry_alert
    points = PointLot.expiring_soon.sum(:remaining_points)
    return nil unless points.positive?

    alert("yellow", "期限が近いポイントが合計#{points}ptあります", nil,
          "ポイント残高が多い顧客と、期限が近いポイントを教えて")
  end

  def alert(severity, title, detail, suggested_question)
    { severity: severity, title: title, detail: detail,
      suggested_question: suggested_question }
  end
end
