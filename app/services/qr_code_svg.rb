# frozen_string_literal: true

require "rqrcode"

# QRコードのSVG生成（伝票画面・棚QRラベルで共通）。
# module_size は表示先に応じて呼び出し側が指定する。
class QrCodeSvg
  def self.call(payload, module_size: 3)
    RQRCode::QRCode.new(payload).as_svg(
      color: "000", shape_rendering: "crispEdges", module_size: module_size,
      standalone: true, use_path: true
    )
  end
end
