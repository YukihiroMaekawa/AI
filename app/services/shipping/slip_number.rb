# frozen_string_literal: true

# 伝票番号の採番ルール（SSOT）。
# 箱割り時に箱ごとに採番する: DSP-YYYYMMDD-<注文IDの下6桁>-<2桁の連番>
# 日付は箱割り実行日。連番は Shipping::BoxPacker::GROUP_ORDER の順
# （通常→メール便→クール便）に振る。
# 引当では採番しない（引当は在庫確保のみで、伝票は箱が決まってから発行する）。
module Shipping::SlipNumber
  def self.for_box(order, sequence, on: Time.zone.today)
    "DSP-#{on.strftime('%Y%m%d')}-#{format('%06d', order.id % 1_000_000)}-#{format('%02d', sequence)}"
  end
end
