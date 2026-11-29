# frozen_string_literal: true

# 引当済み（または出荷済み）の注文でのみ開ける画面のガード。
# 伝票・検品コントローラで共用する。@order が設定済みであること。
module AllocatedOrderGuard
  extend ActiveSupport::Concern

  private

  def guard_allocated_order!(message)
    return if @order.allocated? || @order.shipped?

    redirect_to orders_path, inertia: { errors: { base: message } }
  end
end
