# frozen_string_literal: true

# 入庫確定。入庫予定（ヘッダー）単位で全明細を一括処理する
# （部分入庫はしない）。明細ごとに指定された棚の在庫へ予定数量を
# 加算し、明細に棚と確定日時を記録して、ステータスを「入庫済」にする。
# 明細ごとに賞味期限も指定でき、在庫は「棚 × 賞味期限（ロット）」単位で
# 振り分ける（同じ棚・同じ期限なら既存ロットへ合算、違えば別ロット）。
# 全明細を1つのトランザクションで囲み、途中で失敗したら全て巻き戻す。
class Inbound::InboundReceiver
  class Receive
    def initialize(schedule)
      @schedule = schedule
    end

    # shelf_ids は { 明細ID => 棚ID }、expiry_dates は
    # { 明細ID => 賞味期限（Date、未指定は nil） }（キーは文字列でもよい）。
    # 棚は入庫予定の倉庫配下のものだけを受け付ける
    def call(shelf_ids, expiry_dates = {})
      InboundSchedule.transaction do
        # 状態確認は入庫予定行をロックしてから行う。ロック前の確認だけだと、
        # 同じ入庫予定への同時確定が両方ともチェックを通って在庫が二重に増える。
        # lock! の再読み込みで未保存の変更を消さないよう、ロックした行の
        # 状態・倉庫だけを手元のオブジェクトへ反映して判定する
        locked = InboundSchedule.lock.find(@schedule.id)
        @schedule.assign_attributes(status: locked.status, warehouse_id: locked.warehouse_id)
        raise InvalidStatus, "予定の入庫予定のみ入庫確定できます" unless @schedule.pending?
        received_at = Time.current
        # ロック順をそろえるため棚ID順に処理する
        assignments(shelf_ids, expiry_dates).each do |line, shelf, expiry_date|
          add_to_stock!(line, shelf, expiry_date)
          line.update!(shelf: shelf, received_at: received_at, expiry_date: expiry_date)
        end
        @schedule.update!(status: "received")
        Webhooks::Dispatcher.dispatch_event("inbound_schedule.received", @schedule)
      end
      @schedule
    end

    private

    # 明細ごとの入庫先（棚・賞味期限）の解決結果を棚ID順で返す
    def assignments(shelf_ids, expiry_dates)
      @schedule.inbound_schedule_lines.map do |line|
        [ line, resolve_shelf!(line, shelf_ids), expiry_date_for(line, expiry_dates) ]
      end.sort_by { |line, shelf, _expiry| [ shelf.id, line.id ] }
    end

    # 明細に指定された棚を解決する。未指定・存在しない棚・別倉庫の棚はエラー
    def resolve_shelf!(line, shelf_ids)
      shelf_id = shelf_ids[line.id] || shelf_ids[line.id.to_s]
      if shelf_id.blank?
        raise ShelfNotSpecified, "入庫先の棚が指定されていません（#{line.product_variant.sku_label}）"
      end

      shelf = Shelf.find_by(id: shelf_id)
      if shelf.nil? || shelf.location.warehouse_id != @schedule.warehouse_id
        raise ShelfOutOfWarehouse,
              "入庫先の棚は入庫予定の倉庫（#{@schedule.warehouse.label}）配下から選んでください（#{line.product_variant.sku_label}）"
      end
      shelf
    end

    # 明細に指定された賞味期限を取り出す（未指定は nil）
    def expiry_date_for(line, expiry_dates)
      expiry_dates[line.id] || expiry_dates[line.id.to_s]
    end

    # 棚・賞味期限（ロット）の在庫へ予定数量を加算する
    def add_to_stock!(line, shelf, expiry_date)
      Stock.add_to_lot!(product_variant_id: line.product_variant_id, shelf_id: shelf.id,
                        expiry_date: expiry_date, quantity: line.quantity,
                        movement_kind: "inbound",
                        reference_label: "入庫予定 #{@schedule.schedule_number}")
    end
  end
end
