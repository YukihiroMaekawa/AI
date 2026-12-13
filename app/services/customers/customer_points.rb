# frozen_string_literal: true

# 顧客ポイントの残高増減と台帳記録の入口。
# お金に準ずる値のため、すべての増減で顧客行をロックしてから
# 残高を確認・更新し、台帳（PointTransaction）を同じトランザクションで残す。
# 付与・返還は注文側の処理済み日時と台帳の一意制約で二重実行を防ぐ。
#
# 操作ごとの実装は配下の実行クラス（.call）に分け、ここは
# 呼び出し側向けの入口と、操作で共用するロット処理だけを持つ:
# - 利用: Redeem / RecordRedemption
# - 返還: Refund、付与: Earn、失効: ExpireOverdue、手動増減: Adjust
#
# 有効期限は付与単位（PointLot）で持つ。付与・返還・手動追加は
# その日から6か月有効なロットを作り、利用・手動削減は期限の早い
# ロットから消費する（FEFO）。期限を過ぎた残りは失効バッチ
# （Customers::PointExpirer）で引くほか、各操作の冒頭でも遅延失効させるため、
# バッチ未実行でも期限切れポイントは使えない。
# 残高（customers.point_balance）はロットの残り合計と常に一致させる。
class Customers::CustomerPoints
  # 手動調整の入力エラー（画面ではメッセージをそのまま表示する）
  class InvalidAdjustment < StandardError; end
  # 手動削減が残高を超えた
  class ExceedsBalance < StandardError; end

  # 手動調整の方向（増やす・減らす）
  ADJUST_DIRECTIONS = %w[increase decrease].freeze

  class << self
    # 注文登録時のポイント利用（注文保存の直前）。実装は Redeem
    def redeem_before_create(order)
      Redeem.call(order)
    end

    # 利用の台帳記録（注文保存後）。実装は RecordRedemption
    def record_redemption!(order)
      RecordRedemption.call(order)
    end

    # キャンセル・削除時の利用ポイント返還。実装は Refund
    def refund!(order)
      Refund.call(order)
    end

    # 出荷完了時の付与。実装は Earn
    def earn!(order)
      Earn.call(order)
    end

    # 期限を過ぎたロットの失効。実装は ExpireOverdue
    def expire_overdue!(customer, today: Date.current)
      ExpireOverdue.call(customer, today: today)
    end

    # 顧客詳細画面からの手動増減。実装は Adjust
    def adjust!(customer, direction:, points:, reason: nil)
      Adjust.call(customer, direction: direction, points: points, reason: reason)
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
      ExpireOverdue.call(customer)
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
  end
end
