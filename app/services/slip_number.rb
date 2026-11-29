# frozen_string_literal: true

# 伝票番号の採番ルール（SSOT）。
# 本体番号: DSP-YYYYMMDD-<注文IDの下6桁>（引当時に注文へ採番する）
# 枝番: 本体番号-<2桁の連番>（箱割り時に箱ごとに採番する。
#       連番は BoxPacker::GROUP_ORDER の順＝通常→メール便→クール便に振る）
module SlipNumber
  def self.for_order(order, on: Time.zone.today)
    "DSP-#{on.strftime('%Y%m%d')}-#{format('%06d', order.id % 1_000_000)}"
  end

  def self.for_box(order, sequence)
    "#{order.slip_number}-#{format('%02d', sequence)}"
  end
end
