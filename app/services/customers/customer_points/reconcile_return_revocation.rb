# frozen_string_literal: true

# 返品に応じた付与ポイントの取消・復元の整合。
#
# 取消目標は「付与ポイント × 返品割合（明細金額・税抜の比）」の
# 切り捨てで、返品登録・返品取消・出荷完了（付与）のたびに現在の
# 返品状態から目標を求め直し、台帳上の取消済み分との差分だけを
# 取消（revoked）または復元（revocation_restored）する。累計目標方式
# なので、箱を分けて返品しても端数がずれない。全返品では付与分を
# 全額取り消す。
#
# 取消で残高が不足する場合は残高をマイナスにせず、不足分を
# point_revocation_debt（未回収分）に残す。未回収分は将来の付与・
# 返還・手動追加から相殺され、返品取消で復元する際はまず未回収分を
# 解消してから残りを残高へ戻す（復元ロットは復元日から6か月有効）。
#
# ロック順は注文→顧客（付与・返品登録と同じ）。注文行をロックして
# から台帳の取消済み分を読むため、同時返品でも二重取消にならない。
class Customers::CustomerPoints
  class ReconcileReturnRevocation
    def self.call(order)
      return if order.earned_points.to_i <= 0 || order.points_earned_at.blank?

      Order.transaction do
        order.lock!
        customer = order.customer
        lots = Lots.new(customer)
        lots.prepare_balance!
        delta = target_revoked_points(order) - already_revoked_points(order)
        revoke!(order, customer, lots, delta) if delta.positive?
        restore!(order, customer, lots, -delta) if delta.negative?
      end
    end

    # 取消目標（付与ポイント × 返品割合、切り捨て）
    def self.target_revoked_points(order)
      total_line_amount = order.order_lines.sum { |line| line.quantity * line.unit_price.to_i }
      return 0 if total_line_amount <= 0

      returned = [ returned_line_amount(order), total_line_amount ].min
      order.earned_points * returned / total_line_amount
    end

    # 返品済み箱に入っている当該注文の明細金額（税抜）の合計。
    # まとめ出荷の共通箱では他注文の明細を含めない
    def self.returned_line_amount(order)
      ShipmentBoxItem
        .joins(:shipment_box, allocation: :order_line)
        .where(shipment_boxes: { status: "returned" },
               order_lines: { order_id: order.id })
        .sum("shipment_box_items.quantity * order_lines.unit_price")
    end

    # 台帳上の取消済み分（取消 − 復元）
    def self.already_revoked_points(order)
      transactions = PointTransaction.where(order_id: order.id)
      transactions.where(kind: "revoked").sum(:points) -
        transactions.where(kind: "revocation_restored").sum(:points)
    end

    # 付与取消。残高から引ける分は期限の早いロットから消費し（FEFO）、
    # 不足分は未回収分として残す
    def self.revoke!(order, customer, lots, points)
      deducted = [ customer.point_balance, points ].min
      lots.consume!(deducted) if deducted.positive?
      unrecovered = points - deducted
      customer.update!(
        point_balance: customer.point_balance - deducted,
        point_revocation_debt: customer.point_revocation_debt + unrecovered
      )
      PointTransaction.create!(
        customer: customer, order: order, order_number: order.order_number,
        kind: "revoked", points: points, balance_after: customer.point_balance,
        reason: if unrecovered.positive?
                  "残高不足のため#{unrecovered}ptは未回収（将来の付与等から相殺）"
                end
      )
    end

    # 返品取消による復元。まず未回収分を解消し、残りを残高と
    # 復元日から6か月有効なロットへ戻す
    def self.restore!(order, customer, lots, points)
      debt_reduction = [ customer.point_revocation_debt, points ].min
      credited = points - debt_reduction
      customer.update!(
        point_balance: customer.point_balance + credited,
        point_revocation_debt: customer.point_revocation_debt - debt_reduction
      )
      transaction = PointTransaction.create!(
        customer: customer, order: order, order_number: order.order_number,
        kind: "revocation_restored", points: points,
        balance_after: customer.point_balance,
        reason: debt_reduction.positive? ? "未回収分#{debt_reduction}ptを解消" : nil
      )
      return unless credited.positive?

      lots.grant!(credited, source_kind: "revocation_restored", transaction: transaction)
    end

    private_class_method :target_revoked_points, :returned_line_amount,
                         :already_revoked_points, :revoke!, :restore!
  end
end
