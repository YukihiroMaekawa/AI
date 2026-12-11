# frozen_string_literal: true

require "prawn"
require "rqrcode"

# 配送伝票PDF（A4、箱=伝票単位）。日本語フォント（IPAexゴシック）を埋め込む。
# render_boxes で複数箱を1ドキュメントにまとめられる（箱ごとに1ページ開始）。
class DeliverySlipPdf
  FONT_PATH = Rails.root.join("app/assets/fonts/ipaexg.ttf").to_s

  def initialize(box)
    @box = box
    @order = box.order
  end

  def render
    self.class.render_boxes([ @box ])
  end

  def self.render_boxes(boxes)
    Prawn::Document.new(page_size: "A4", margin: 40) do |pdf|
      pdf.font_families.update("IPA" => { normal: FONT_PATH, bold: FONT_PATH })
      pdf.font "IPA"

      boxes.each_with_index do |box, index|
        pdf.start_new_page if index.positive?
        new(box).draw(pdf)
      end
    end.render
  end

  # 1箱分の伝票を pdf の現在ページに描く
  def draw(pdf)
    draw_header(pdf)
    draw_recipient(pdf)
    draw_items(pdf)
  end

  private

  def draw_header(pdf)
    pdf.text "配送伝票", size: 22, style: :bold
    pdf.move_down 6
    pdf.text "伝票番号: #{@box.slip_number}", size: 12
    # まとめ出荷の箱では同梱注文の注文番号をすべて併記する
    pdf.text "注文番号: #{@box.order_numbers.join('、')}", size: 12
    pdf.text "配送種別: #{@box.delivery_type_label}", size: 12
    # 危険物・割れ物を含む箱は伝票の見出しで分かるようにする
    if @box.handling_labels.any?
      pdf.text "取扱注意: #{@box.handling_labels.join('、')}", size: 14, style: :bold
    end
    pdf.text "配送業者: #{@order.carrier_label}", size: 12
    pdf.text "配送予定日: #{@order.delivery_date}", size: 12
    pdf.move_down 12
  end

  def draw_recipient(pdf)
    pdf.text "お届け先", size: 14, style: :bold
    pdf.text @order.recipient_name, size: 12
    pdf.text @order.recipient_address, size: 12
    pdf.text "電話: #{@order.recipient_phone}" if @order.recipient_phone.present?
    pdf.move_down 12
  end

  def draw_items(pdf)
    pdf.text "箱の中身", size: 14, style: :bold
    pdf.move_down 4

    sorted_items.each do |item|
      draw_item(pdf, item)
    end
  end

  # 中身はロケーション・棚の順に並べる
  def sorted_items
    @box.items.includes(allocation: { stock: [ :product, { shelf: :location } ] })
        .joins(allocation: { stock: { shelf: :location } })
        .order("locations.code", "shelves.code")
  end

  def draw_item(pdf, item)
    alloc = item.allocation
    stock = alloc.stock
    y = pdf.cursor
    product = stock.product
    handling = product.handling_labels
    name_line = handling.any? ? "#{product.label}【#{handling.join('・')}】" : product.label
    pdf.text_box(
      "#{name_line}\n" \
      "#{stock.shelf.full_label}\n" \
      "数量: #{item.quantity}",
      at: [ 0, y ], width: 400, size: 11, leading: 4
    )
    qr_png = RQRCode::QRCode.new(alloc.qr_payload).as_png(size: 120, border_modules: 2)
    pdf.image StringIO.new(qr_png.to_s), at: [ 440, y ], width: 70
    pdf.move_down 62
    pdf.stroke_horizontal_rule
    pdf.move_down 8
  end
end
