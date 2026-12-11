# frozen_string_literal: true

require "prawn"

# ピッキングリストPDF（A4、箱割り番号単位）。棚順に集める作業用の一覧で、
# 棚×商品×ロットの合計数量と伝票ごとの内訳を印字する。
# 日本語フォントは配送伝票PDF（DeliverySlipPdf）と共通の基盤を使う。
class PickingListPdf
  # 1行分の描画に必要な高さの目安（これを下回ったら改ページする）
  ROW_HEIGHT = 62

  def initialize(packing_run, rows)
    @packing_run = packing_run
    @rows = rows
  end

  def render
    Prawn::Document.new(page_size: "A4", margin: 40) do |pdf|
      pdf.font_families.update("IPA" => { normal: DeliverySlipPdf::FONT_PATH,
                                          bold: DeliverySlipPdf::FONT_PATH })
      pdf.font "IPA"

      draw_header(pdf)
      @rows.each { |row| draw_row(pdf, row) }
    end.render
  end

  private

  def draw_header(pdf)
    pdf.text "ピッキングリスト", size: 22, style: :bold
    pdf.move_down 6
    pdf.text "箱割り番号: #{@packing_run.id}", size: 12
    pdf.text "伝票数: #{@packing_run.boxes_count} / 注文件数: #{@packing_run.orders_count} / " \
             "合計数量: #{@rows.sum { |row| row[:total_quantity] }}", size: 12
    pdf.move_down 12
  end

  def draw_row(pdf, row)
    pdf.start_new_page if pdf.cursor < ROW_HEIGHT
    pdf.text "#{row[:shelf_label]}　#{row[:product_code]} #{row[:product_name]}",
             size: 12, style: :bold
    pdf.move_down 4
    pdf.text "ロット: #{row[:lot_number]}　賞味期限: #{row[:expiry_date] || 'なし'}　" \
             "合計数量: #{row[:total_quantity]}", size: 11
    pdf.text "内訳: #{slips_text(row)}", size: 11
    pdf.move_down 4
    pdf.stroke_horizontal_rule
    pdf.move_down 8
  end

  def slips_text(row)
    row[:slips].map { |slip| "#{slip[:slip_number]} × #{slip[:quantity]}" }.join("、")
  end
end
