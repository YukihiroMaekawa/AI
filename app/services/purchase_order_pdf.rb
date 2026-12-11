# frozen_string_literal: true

require "prawn"

# 発注書PDF（A4、仕入先宛）。明細（商品・数量・税抜単価・税率・金額）と
# 税率ごとの内訳、税抜小計・税額・合計金額を印字する。
# 金額の計算は PurchaseOrder が正で、ここでは印字だけを行う。
# 日本語フォントは配送伝票PDF（DeliverySlipPdf）と共通の基盤を使う。
class PurchaseOrderPdf
  # 1明細分の描画に必要な高さの目安（これを下回ったら改ページする）
  ROW_HEIGHT = 34

  def initialize(purchase_order)
    @purchase_order = purchase_order
  end

  def render
    Prawn::Document.new(page_size: "A4", margin: 40) do |pdf|
      pdf.font_families.update("IPA" => { normal: DeliverySlipPdf::FONT_PATH,
                                          bold: DeliverySlipPdf::FONT_PATH })
      pdf.font "IPA"

      draw_header(pdf)
      @purchase_order.purchase_order_lines.each { |line| draw_line(pdf, line) }
      draw_totals(pdf)
    end.render
  end

  private

  def draw_header(pdf)
    supplier = @purchase_order.supplier
    pdf.text "発注書", size: 22, style: :bold
    pdf.move_down 10
    pdf.text "#{supplier.label} 御中", size: 14, style: :bold
    pdf.move_down 6
    pdf.text supplier.address.to_s, size: 11 if supplier.address.present?
    pdf.move_down 10
    pdf.text "発注番号: #{@purchase_order.order_number}", size: 12
    pdf.move_down 4
    pdf.text "発注日: #{@purchase_order.order_date}　" \
             "納品希望日: #{@purchase_order.desired_delivery_date}", size: 12
    pdf.text "納品先倉庫: #{@purchase_order.warehouse.label}", size: 12
    pdf.move_down 6
    pdf.text "合計金額（税込）: #{yen(@purchase_order.total_amount)}", size: 14, style: :bold
    pdf.move_down 6
    pdf.stroke_horizontal_rule
    pdf.move_down 8
  end

  def draw_line(pdf, line)
    pdf.start_new_page if pdf.cursor < ROW_HEIGHT
    pdf.text "#{line.product.label}", size: 12, style: :bold
    pdf.text "数量: #{line.quantity}　単価（税抜）: #{yen(line.unit_price)}　" \
             "税率: #{line.tax_rate}%　金額（税抜）: #{yen(line.amount)}", size: 11
    pdf.move_down 4
    pdf.stroke_horizontal_rule
    pdf.move_down 6
  end

  def draw_totals(pdf)
    pdf.move_down 6
    pdf.text "税抜小計: #{yen(@purchase_order.subtotal)}", size: 12
    @purchase_order.tax_breakdown.each do |row|
      pdf.text "消費税（#{row[:tax_rate]}%対象 #{yen(row[:taxable_amount])}）: " \
               "#{yen(row[:tax_amount])}", size: 12
    end
    pdf.text "合計金額（税込）: #{yen(@purchase_order.total_amount)}", size: 14, style: :bold
  end

  def yen(amount)
    "#{amount.to_s.gsub(/(\d)(?=(\d{3})+(?!\d))/, '\\1,')}円"
  end
end
