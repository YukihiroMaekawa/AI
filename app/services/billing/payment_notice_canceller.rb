# frozen_string_literal: true

# 支払い通知の取消。発行済みだけ取り消せる。取消後は同じ仕入先・
# 同じ締め日で再発行できる（仕入れを直してから発行し直すための入口）。
class Billing::PaymentNoticeCanceller
  def self.call(notice:)
    SupplierPaymentNotice.transaction do
      notice.lock!
      ensure_cancellable!(notice)
      notice.update!(status: :cancelled, cancelled_at: Time.current)
    end
    notice
  end

  def self.ensure_cancellable!(notice)
    return if notice.issued?

    raise Billing::InvalidOperation, "発行済みの支払い通知だけ取り消せます"
  end
  private_class_method :ensure_cancellable!
end
