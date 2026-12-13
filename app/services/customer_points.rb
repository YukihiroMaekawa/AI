# frozen_string_literal: true

# 顧客ポイントの残高増減と台帳記録を一手に担うサービス。
# お金に準ずる値のため、すべての増減で顧客行をロックしてから
# 残高を確認・更新し、台帳（PointTransaction）を同じトランザクションで残す。
# 付与・返還は注文側の処理済み日時と台帳の一意制約で二重実行を防ぐ。
#
# 有効期限は付与単位（PointLot）で持つ。付与・返還・手動追加は
# その日から6か月有効なロットを作り、利用・手動削減は期限の早い
# ロットから消費する（FEFO）。期限を過ぎた残りは失効バッチ
# （PointExpirer）で引くほか、各操作の冒頭でも遅延失効させるため、
# バッチ未実行でも期限切れポイントは使えない。
# 残高（customers.point_balance）はロットの残り合計と常に一致させる。
class CustomerPoints
  class << self
    # 注文登録時のポイント利用（注文保存の直前）。
    # 残高不足なら注文にエラーを付けて保存を止める（false を返す）。
    # 台帳は注文IDが確定する保存後に record_redemption! で残す。
    # 消費は期限の早いロットから（FEFO）。
    def redeem_before_create(order)
      return true if order.used_points.to_i <= 0

      customer = order.customer
      customer.lock!
      prepare_balance!(customer)
      if customer.point_balance < order.used_points
        order.errors.add(:used_points, "がポイント残高（#{customer.point_balance}pt）を超えています")
        return false
      end

      consume_lots!(customer, order.used_points)
      customer.update!(point_balance: customer.point_balance - order.used_points)
      order.instance_variable_set(:@point_balance_after_redeem, customer.point_balance)
      true
    end

    # 利用の台帳記録（注文保存後）。残高は redeem_before_create で減算済み。
    def record_redemption!(order)
      return if order.used_points.to_i <= 0
      return if PointTransaction.exists?(order_id: order.id, kind: "redeemed")

      balance_after = order.instance_variable_get(:@point_balance_after_redeem)
      balance_after = order.customer.reload.point_balance if balance_after.nil?
      PointTransaction.create!(
        customer: order.customer, order: order, order_number: order.order_number,
        kind: "redeemed", points: order.used_points, balance_after: balance_after
      )
    end

    # キャンセル・削除時の利用ポイント返還。付与済みの注文は返還しない
    # （出荷完了後にキャンセルされても、利用分と付与分の両取りを防ぐ）。
    # 返還分は返還日から6か月有効な新規ロットとして戻す
    # （元のロットの期限を引き継ぐと、返還時点で既に期限切れの
    #  ポイントが戻ってしまうため）。
    def refund!(order)
      return if order.used_points.to_i <= 0 || order.points_earned_at.present?

      customer = order.customer
      customer.lock!
      # ロック待ちの間に別処理が返還済みにしていないか、DBの最新値で確認する
      return if Order.where(id: order.id).pick(:points_refunded_at).present?
      return if PointTransaction.exists?(order_id: order.id, kind: "refunded")

      prepare_balance!(customer)
      customer.update!(point_balance: customer.point_balance + order.used_points)
      transaction = PointTransaction.create!(
        customer: customer, order: order, order_number: order.order_number,
        kind: "refunded", points: order.used_points,
        balance_after: customer.point_balance
      )
      grant_lot!(customer, order.used_points, source_kind: "refunded",
                  transaction: transaction)
      order.update_columns(points_refunded_at: Time.current, updated_at: Time.current)
    end

    # 出荷完了時の付与（税込金額 × ランク別還元率、1pt未満切り捨て）。
    # ランクは当該注文を含む累計購入金額で判定する（CustomerRank 参照）。
    # 価格未設定の注文は金額未確定のため付与しない。
    # 全箱出荷完了の遷移で1回だけ呼ぶ想定だが、
    # 処理済み日時と台帳の一意制約でも二重付与を防ぐ。
    # 付与分は付与日から6か月有効なロットになる。
    def earn!(order)
      customer = order.customer
      customer.lock!
      prepare_balance!(customer)
      points = earn_points(order, customer)
      return if points <= 0
      return if Order.where(id: order.id).pick(:points_earned_at).present?
      return if PointTransaction.exists?(order_id: order.id, kind: "earned")

      customer.update!(point_balance: customer.point_balance + points)
      transaction = PointTransaction.create!(
        customer: customer, order: order, order_number: order.order_number,
        kind: "earned", points: points, balance_after: customer.point_balance
      )
      grant_lot!(customer, points, source_kind: "earned", transaction: transaction)
      order.update_columns(earned_points: points, points_earned_at: Time.current,
                           updated_at: Time.current)
      order.earned_points = points
      order.points_earned_at = Time.current
    end

    # 期限を過ぎたロットの失効（顧客行ロック済みが前提）。
    # 失効分を残高から引き、台帳へ「失効」を1行残す。失効した
    # ポイント数を返す。失効バッチと各操作の遅延失効で共用する。
    def expire_overdue!(customer, today: Date.current)
      lots = customer.point_lots.overdue(today).fefo.lock.load
      expired_points = lots.sum(&:remaining_points)
      return 0 if expired_points <= 0

      lots.each { |lot| lot.update!(remaining_points: 0) }
      # 残高とロット合計がずれていても残高をマイナスにしない
      deducted = [ expired_points, customer.point_balance ].min
      customer.update!(point_balance: customer.point_balance - deducted)
      PointTransaction.create!(
        customer: customer, kind: "expired", points: expired_points,
        balance_after: customer.point_balance
      )
      expired_points
    end

    # 付与ロットの作成（付与・返還・手動追加で共用）。
    # 有効期限は付与日から6か月（PointLot.expires_on_for が正）。
    def grant_lot!(customer, points, source_kind:, transaction: nil, granted_on: Date.current)
      customer.point_lots.create!(
        point_transaction: transaction, source_kind: source_kind,
        granted_points: points, remaining_points: points,
        expires_on: PointLot.expires_on_for(granted_on)
      )
    end

    # ロットのFEFO消費（利用・手動削減で共用。顧客行ロック済みが前提）。
    # 残高の確認と減算は呼び出し側が行う。
    def consume_lots!(customer, points)
      remaining = points
      customer.point_lots.available.fefo.lock.each do |lot|
        break if remaining <= 0

        consumed = [ lot.remaining_points, remaining ].min
        lot.update!(remaining_points: lot.remaining_points - consumed)
        remaining -= consumed
      end
      # 残高とロット合計の不整合で消費しきれない場合は止める
      # （prepare_balance! で整合させてから呼ぶ想定）
      raise "ポイントロットが不足しています（顧客 #{customer.code}）" if remaining.positive?
    end

    # 操作前の残高整合: 期限切れロットを失効させ、ロット合計と残高の
    # ずれを寄せる。顧客行ロック済みが前提。
    def prepare_balance!(customer)
      expire_overdue!(customer)
      reconcile_lots!(customer)
    end

    private

    # ロット合計と残高の整合。ロットが不足する分（移行前の残高や
    # 直接登録された残高）は、その日から6か月有効な移行ロットとして
    # 引き継ぐ。ロットが余る分は期限の遅いロットから削る
    # （期限の近いポイントを優先して残す）。
    def reconcile_lots!(customer)
      lots_total = customer.point_lots.sum(:remaining_points)
      difference = customer.point_balance - lots_total
      return if difference.zero?

      if difference.positive?
        grant_lot!(customer, difference, source_kind: "migration")
      else
        excess = -difference
        customer.point_lots.available.order(expires_on: :desc, id: :desc).lock.each do |lot|
          break if excess <= 0

          reduced = [ lot.remaining_points, excess ].min
          lot.update!(remaining_points: lot.remaining_points - reduced)
          excess -= reduced
        end
      end
    end

    # 付与ポイント数（税込金額 × 還元率、切り捨て）。
    # 金額未確定（価格未設定）の注文は0
    def earn_points(order, customer)
      total_amount = order.total_amount
      return 0 if total_amount.nil?

      rate = CustomerRank.info_for(customer)[:point_rate_percent]
      total_amount * rate / 100
    end
  end
end
