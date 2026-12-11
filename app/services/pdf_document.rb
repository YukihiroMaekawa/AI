# frozen_string_literal: true

require "prawn"

# 帳票PDFの共通基盤（A4、日本語フォント IPAexゴシック埋め込み）。
# 各帳票クラスはこれを継承し、draw(pdf) にレイアウトだけを書く。
class PdfDocument
  FONT_PATH = Rails.root.join("app/assets/fonts/ipaexg.ttf").to_s

  def render
    self.class.build { |pdf| draw(pdf) }
  end

  # 共通設定のドキュメントを作り、ブロックで描画してPDFバイナリを返す
  def self.build
    Prawn::Document.new(page_size: "A4", margin: 40) do |pdf|
      pdf.font_families.update("IPA" => { normal: FONT_PATH, bold: FONT_PATH })
      pdf.font "IPA"

      yield pdf
    end.render
  end

  private

  # 残り高さが height 未満なら改ページする（行単位の改ページ判定）
  def start_new_page_unless_fits(pdf, height)
    pdf.start_new_page if pdf.cursor < height
  end
end
