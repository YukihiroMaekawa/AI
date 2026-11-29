# frozen_string_literal: true

require "prawn"
require "rqrcode"

# 配送伝票PDF（A4）。日本語フォント（IPAexゴシック）を埋め込む。
class DeliverySlipPdf
  FONT_PATH = Rails.root.join("app/assets/fonts/ipaexg.ttf").to_s

  def initialize(order)
    @order = order
  end

  def render
    order = @order
    Prawn::Document.new(page_size: "A4", margin: 40) do |pdf|
      pdf.font_families.update("IPA" => { normal: FONT_PATH, bold: FONT_PATH })
      pdf.font "IPA"

      pdf.text "配送伝票", size: 22, style: :bold
      pdf.move_down 6
      pdf.text "伝票番号: #{order.slip_number}", size: 12
      pdf.text "注文番号: #{order.order_number}", size: 12
      pdf.text "配送業者: #{order.carrier_label}", size: 12
      pdf.text "配送予定日: #{order.delivery_date}", size: 12
      pdf.move_down 12

      pdf.text "お届け先", size: 14, style: :bold
      pdf.text order.recipient_name, size: 12
      pdf.text order.recipient_address, size: 12
      pdf.text "電話: #{order.recipient_phone}" if order.recipient_phone.present?
      pdf.move_down 12

      pdf.text "引当明細", size: 14, style: :bold
      pdf.move_down 4

      allocations = order.allocations.includes(stock: [ :product, { shelf: :location } ])
                    .joins(stock: { shelf: :location })
                    .order("locations.code", "shelves.code")
      allocations.each do |alloc|
        stock = alloc.stock
        y = pdf.cursor
        pdf.text_box(
          "#{stock.product.code} #{stock.product.name}\n" \
          "#{stock.shelf.location.code} #{stock.shelf.location.name} / 棚#{stock.shelf.code}\n" \
          "数量: #{alloc.quantity}",
          at: [ 0, y ], width: 400, size: 11, leading: 4
        )
        qr_png = RQRCode::QRCode.new(alloc.qr_payload).as_png(size: 120, border_modules: 2)
        pdf.image StringIO.new(qr_png.to_s), at: [ 440, y ], width: 70
        pdf.move_down 62
        pdf.stroke_horizontal_rule
        pdf.move_down 8
      end
    end.render
  end
end
