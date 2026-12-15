# frozen_string_literal: true

# ポイントロット（付与単位）の操作。付与・FEFO消費・残高整合を担う。
#
# 前提は「顧客行をロック済みで、トランザクションの中にいること」。
# 呼び出し側の注意に頼らず、生成時にトランザクション内であることを
# 確認して顧客行をロックし直す（同じトランザクション内での再ロックは
# 冪等）ことで、前提をこのクラス自身が守る。トランザクションの外では
# ロックが即座に解けてしまうため、生成自体を止める。
# 残高（customers.point_balance）の増減と台帳記録は呼び出し側の
# 操作クラス（Earn / Redeem / Refund / Adjust）が担う。
class Customers::CustomerPoints
  class Lots
    def initialize(customer)
      @customer = customer
      ensure_locked!
    end

    # 付与ロットの作成（付与・手動追加で共用）。
    # 有効期限は付与日から6か月（PointLot.expires_on_for が正）。
    # expires_on を明示した場合はその期限で作る（返還の猶予ロット用）。
    def grant!(points, source_kind:, transaction: nil, granted_on: Date.current,
               expires_on: nil)
      @customer.point_lots.create!(
        point_transaction: transaction, source_kind: source_kind,
        granted_points: points, remaining_points: points,
        expires_on: expires_on || PointLot.expires_on_for(granted_on)
      )
    end

    # ロットのFEFO消費（利用・手動削減で共用）。
    # 残高の確認と減算は呼び出し側が行う。
    # 消費内訳（[{ lot:, points: }]）を返す。利用側はこれを
    # PointLotConsumption に記録し、返還時に元のロットへ戻す。
    def consume!(points)
      remaining = points
      breakdown = []
      @customer.point_lots.available.fefo.lock.each do |lot|
        break if remaining <= 0

        consumed = [ lot.remaining_points, remaining ].min
        lot.update!(remaining_points: lot.remaining_points - consumed)
        breakdown << { lot: lot, points: consumed }
        remaining -= consumed
      end
      # 残高とロット合計の不整合で消費しきれない場合は止める
      # （prepare_balance! で整合させてから呼ぶ想定）
      raise "ポイントロットが不足しています（顧客 #{@customer.code}）" if remaining.positive?

      breakdown
    end

    # 利用時の消費内訳に沿った返還。期限内のロットは元のロットの
    # 残りへ戻し（有効期限は元のまま延びない）、返還時点で既に
    # 期限を過ぎていた分だけ、返還日から REFUND_GRACE_DAYS 日
    # 有効な猶予ロットとしてまとめて戻す。
    def restore!(consumptions, transaction:)
      grace_points = 0
      consumptions.each do |consumption|
        lot = consumption.point_lot
        lot.lock!
        if lot.expires_on >= Date.current
          lot.update!(remaining_points: lot.remaining_points + consumption.points)
        else
          grace_points += consumption.points
        end
      end
      return if grace_points <= 0

      grant!(grace_points, source_kind: "refunded", transaction: transaction,
             expires_on: Date.current + PointLot::REFUND_GRACE_DAYS)
    end

    # 注文の利用分を、まだ返還されていない消費内訳に沿って戻す
    # （キャンセル返還と未出荷中の使用ポイント減少で共用）。
    # 未回収分と相殺した分は戻さず、残高へ入る分（credited）だけを
    # 戻す。相殺分は期限の遅い消費分から充てるため、期限の近い
    # 消費分から順に credited まで戻す。返還内訳は返還台帳に
    # 記録し、次回の返還で同じ消費分を二重に戻さない。
    # 内訳の合計が credited に満たない分（内訳記録の導入前の注文
    # など）は、従来どおり返還日から6か月有効な新規ロットとして戻す。
    def restore_for_order!(order, transaction:, credited:)
      return if credited <= 0

      restoring = unrestored_consumptions(order, credited)
      restoring.each do |consumption|
        transaction.point_lot_consumptions.create!(
          point_lot: consumption.point_lot, points: consumption.points
        )
      end
      restore!(restoring, transaction: transaction)
      remaining = credited - restoring.sum(&:points)
      return if remaining <= 0

      grant!(remaining, source_kind: "refunded", transaction: transaction)
    end

    # 付与取消の未回収分と相殺できるポイント数（付与・返還・手動追加で
    # 共用）。残高を増やす操作は、まず未回収分を返済してから残りを
    # 残高へ入れる。実際の残高・未回収分の更新と台帳記録は呼び出し側が
    # 行うため、ここでは相殺額の計算だけを担う。
    def debt_offset(points)
      [ @customer.point_revocation_debt, points ].min
    end

    # 操作前の残高整合: 期限切れロットを失効させ、ロット合計と残高の
    # ずれを寄せる。
    def prepare_balance!
      ExpireOverdue.call(@customer)
      reconcile!
    end

    private

    # まだ返還されていない消費内訳を、期限の近いロットから
    # credited まで切り取る。返還済み分は返還台帳に記録された
    # 内訳（restore_for_order! が残す）で差し引く。
    def unrestored_consumptions(order, credited)
      redeemed = consumption_totals(order, "redeemed")
      restored = consumption_totals(order, "refunded")
      restoring = []
      remaining = credited
      PointLot.where(id: redeemed.keys).order(:expires_on, :id).each do |lot|
        break if remaining <= 0

        unrestored = redeemed[lot.id] - restored.fetch(lot.id, 0)
        next if unrestored <= 0

        points = [ unrestored, remaining ].min
        restoring << PointLotConsumption.new(point_lot: lot, points: points)
        remaining -= points
      end
      restoring
    end

    def consumption_totals(order, kind)
      PointLotConsumption
        .joins(:point_transaction)
        .where(point_transactions: { order_id: order.id, kind: kind })
        .group(:point_lot_id).sum(:points)
    end

    # 前提の担保。トランザクションの外では行ロックが保持できないため止め、
    # 中では顧客行をロックし直して最新値を読み直す。
    def ensure_locked!
      unless Customer.connection.transaction_open?
        raise "ポイントロット操作はトランザクションの中で行ってください（顧客 #{@customer.code}）"
      end

      @customer.lock!
    end

    # ロット合計と残高の整合。ロットが不足する分（移行前の残高や
    # 直接登録された残高）は、その日から6か月有効な移行ロットとして
    # 引き継ぐ。ロットが余る分は期限の遅いロットから削る
    # （期限の近いポイントを優先して残す）。
    def reconcile!
      lots_total = @customer.point_lots.sum(:remaining_points)
      difference = @customer.point_balance - lots_total
      return if difference.zero?

      return grant!(difference, source_kind: "migration") if difference.positive?

      excess = -difference
      @customer.point_lots.available.order(expires_on: :desc, id: :desc).lock.each do |lot|
        break if excess <= 0

        reduced = [ lot.remaining_points, excess ].min
        lot.update!(remaining_points: lot.remaining_points - reduced)
        excess -= reduced
      end
    end
  end
end
