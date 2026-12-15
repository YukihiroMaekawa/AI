# frozen_string_literal: true

# バッチ処理の開始を共通化する。
# 「BatchRun レコードを作成 → ジョブを投入」を1か所にまとめ、
# 呼び出し側は作成されたバッチへのリダイレクトだけを行う。
# バッチ種別と実行ジョブの対応はここが正で、呼び出し側は kind だけを渡す。
class BatchStarter
  JOBS = {
    "bulk_allocation" => BulkAllocationJob,
    "csv_import" => CsvImportJob,
    "inbound_csv_import" => InboundCsvImportJob,
    "box_packing" => BoxPackingJob,
    "slip_export" => SlipExportJob,
    "bulk_shipping" => BulkShippingJob,
    "shortage_simulation" => ShortageSimulationJob,
    "customer_mail" => CustomerMailJob
  }.freeze

  # broadcaster はテストでダブルに差し替えられるよう注入可能にする
  def self.call(kind:, total_count:, input: {}, payload: nil,
                broadcaster: BatchRunBroadcaster.new)
    batch = nil
    # レコード作成とジョブ投入を1トランザクションにし、投入だけ失敗して
    # 「永遠に待機中のバッチ」が残らないようにする（GoodJob は同一DB書き込み）
    BatchRun.transaction do
      batch = BatchRun.create!(
        kind: kind,
        total_count: total_count,
        input: input,
        payload: payload
      )
      JOBS.fetch(kind).perform_later(batch.id)
    end
    # 受付（待機中）をバッチ管理画面へリアルタイム配信する
    broadcaster.call(batch)
    batch
  end
end
