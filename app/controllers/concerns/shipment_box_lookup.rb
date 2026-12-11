# frozen_string_literal: true

# 伝票（箱）単位の画面で共通する、箱の取得と「箱割り済みの注文のみ」ガード。
# ガードで弾くときのメッセージは利用側が packed_order_required_message で定義する。
module ShipmentBoxLookup
  extend ActiveSupport::Concern

  included do
    before_action :set_box
    before_action :require_packed_order
  end

  private

  def set_box
    @box = ShipmentBox.find(params[:id])
    @order = @box.order
  end

  def require_packed_order
    # 箱割り以降（出荷済・一部返品・全返品を含む）の注文だけが対象
    return if Order::BOX_DERIVED_STATUSES.include?(@order.status)

    redirect_to packings_path, inertia: { errors: { base: packed_order_required_message } }
  end
end
