# frozen_string_literal: true

require "fileutils"

# 伝票出力（US-13）: 箱割り番号（PackingRun）単位で伝票PDFを保存先フォルダに書き出す。
#
# 保存先は本番ではクラウドストレージを想定し、ローカルではその代替フォルダに保存する。
# ルートは ENV["SLIP_EXPORT_DIR"] で変更でき、既定は storage/slip_exports。
# 構成: <ルート>/<出力日YYYYMMDD>/<箱割り番号>/
#   - <伝票番号>.pdf          … 伝票ごとのPDF
#   - packing_<箱割り番号>_all.pdf … その run の全伝票をまとめたPDF
# 両方を必ず生成し、全箱の生成が成功したら run.exported_at をセットする。
class SlipExporter
  class ExportError < StandardError; end

  def self.default_root
    ENV["SLIP_EXPORT_DIR"].presence || Rails.root.join("storage/slip_exports").to_s
  end

  def initialize(run, root_dir: nil)
    @run = run
    @root_dir = root_dir || self.class.default_root
  end

  # 生成した伝票数（箱数）を返す。失敗時は例外を投げ、exported_at はセットしない。
  def export!
    boxes = @run.shipment_boxes.includes(:order, items: { allocation: { stock: [ :product, { shelf: :location } ] } })
            .sort_by { |box| [ box.order_id, box.sequence ] }
    raise ExportError, "箱割り番号 #{@run.id} には箱がありません" if boxes.empty?

    dir = File.join(@root_dir, Date.current.strftime("%Y%m%d"), @run.id.to_s)
    FileUtils.mkdir_p(dir)
    boxes.each do |box|
      File.binwrite(File.join(dir, "#{box.slip_number}.pdf"), DeliverySlipPdf.new(box).render)
    end
    File.binwrite(File.join(dir, "packing_#{@run.id}_all.pdf"), DeliverySlipPdf.render_boxes(boxes))

    @run.update!(exported_at: Time.current)
    WebhookDispatcher.dispatch(
      event: "slip_export.completed",
      data: WebhookPayload.data_for("slip_export.completed", @run),
      subject_label: WebhookPayload.subject_label(@run)
    )
    boxes.size
  end
end
