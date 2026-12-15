# frozen_string_literal: true

# 顧客詳細画面からの手動増減。理由付きで台帳に残し、作られた台帳行を返す。
# direction: "increase"（増やす）/ "decrease"（減らす）
# points: 1以上の整数（整数文字列も可）。残高がマイナスになる減算は不可。
# 追加分は追加日から6か月有効なロットになり、削減は期限の早い
# ロットから消費する（FEFO）。期限切れ分は先に失効させるため、
# 削減可能額は期限内の残高まで。付与取消の未回収分が残っている
# 場合は追加分から先に相殺し、残りだけを残高とロットへ入れる。
class Customers::CustomerPoints
  class Adjust
    def self.call(customer, direction:, points:, reason: nil)
      kind = adjustment_kind!(direction)
      amount = adjustment_amount!(points)
      normalized_reason = normalize_reason!(reason)

      transaction = nil
      Customer.transaction do
        lots = Lots.new(customer)
        lots.prepare_balance!
        offset = kind == "manual_increase" ? lots.debt_offset(amount) : 0
        new_balance = adjusted_balance!(customer, kind, amount - offset)
        lots.consume!(amount) if kind == "manual_decrease"
        customer.update!(
          point_balance: new_balance,
          point_revocation_debt: customer.point_revocation_debt - offset
        )
        transaction = PointTransaction.create!(
          customer: customer, kind: kind, points: amount,
          balance_after: new_balance,
          reason: reason_with_offset(normalized_reason, offset)
        )
        credited = amount - offset
        if kind == "manual_increase" && credited.positive?
          lots.grant!(credited, source_kind: "manual_increase", transaction: transaction)
        end
      end
      transaction
    end

    # 手動調整の方向を台帳の種別へ寄せる（不正な方向はエラー）
    def self.adjustment_kind!(direction)
      unless Customers::CustomerPoints::ADJUST_DIRECTIONS.include?(direction.to_s)
        raise Customers::CustomerPoints::InvalidAdjustment, "増やす・減らすのどちらかを選択してください"
      end

      "manual_#{direction}"
    end

    # 手動調整のポイント数の検証（1以上の整数のみ受け付ける。
    # 小数は切り捨てずにエラーにする）
    def self.adjustment_amount!(points)
      amount = case points
      when Integer then points
      when String then Integer(points, exception: false)
      end
      if amount.nil? || amount < 1
        raise Customers::CustomerPoints::InvalidAdjustment, "ポイント数は1以上の整数で入力してください"
      end

      amount
    end

    # 理由は任意。前後の空白を除き、空なら nil（台帳には残さない）
    def self.normalize_reason!(reason)
      normalized = reason.to_s.strip.presence
      if normalized && normalized.length > 255
        raise Customers::CustomerPoints::InvalidAdjustment, "理由は255文字以内で入力してください"
      end

      normalized
    end

    # 調整後の残高。減算で残高を割り込む場合はロック後の最新残高で判定して止める
    def self.adjusted_balance!(customer, kind, amount)
      return customer.point_balance + amount if kind == "manual_increase"

      if amount > customer.point_balance
        raise Customers::CustomerPoints::ExceedsBalance,
              "ポイント残高（#{customer.point_balance}pt）を超える減算はできません"
      end

      customer.point_balance - amount
    end

    # 台帳の理由。未回収分と相殺した場合はその旨を添える
    # （理由の上限255文字に収まるよう切り詰める）
    def self.reason_with_offset(reason, offset)
      return reason if offset <= 0

      note = "付与取消の未回収分#{offset}ptと相殺"
      [ reason, note ].compact.join(" / ").truncate(255)
    end

    private_class_method :adjustment_kind!, :adjustment_amount!,
                         :normalize_reason!, :adjusted_balance!, :reason_with_offset
  end
end
