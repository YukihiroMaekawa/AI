# frozen_string_literal: true

# 一括箱割りジョブ。対象注文を同一出荷先ごとにグループ化して箱割りし、
# 結果をバッチ履歴に残す。同一出荷先（宛名・住所・配送予定日・配送業者・
# 出荷元倉庫が一致）の注文は、注文を分けたまま箱だけ共通にするまとめ出荷になる。
# グループ化は一括対象に含まれる注文の中だけで行い、対象外の注文は巻き込まない
# （一括対象の選択が作業者の意思表示のため。個別箱割りも単独のまま）。
class BoxPackingJob < ApplicationJob
  queue_as :default

  # 箱割りサービスの差し替え口（テストで委譲を検証するため。CsvImportJob の importer_class と同じ作法）
  class_attribute :packer_class, default: Shipping::BoxPacker

  private

  def run_batch(batch)
    ids = Array(batch.input["order_ids"]).map(&:to_i)
    # 一括箱割り1回の実行 = 箱割り番号1つ。対象注文全部の箱に同じ run を付ける
    run = PackingRun.create!
    begin
      targets = Order.where(id: ids).allocated.in_delivery_order
      record_total_count(batch, targets.count)
      details, success, failure = pack_groups(targets, run)
      batch.finish!(success_count: success, failure_count: failure, details: details)
    ensure
      # 箱が1つもできなかった run は番号だけ残らないよう削除する。
      # 正常終了時だけでなく、想定外の例外でジョブが落ちた場合も掃除する
      run.destroy! if run.shipment_boxes.empty?
    end
  end

  # 同一出荷先グループごとに箱割りし、注文ごとの結果（details）と
  # 成功・失敗件数を集計する。1グループの失敗では止めず次へ進む
  def pack_groups(targets, run)
    details = []
    success = 0
    failure = 0
    Shipping::BoxPacker.consolidation_groups(targets).each do |group|
      begin
        self.class.packer_class.new(group).call(packing_run: run)
        group.each do |order|
          details << { "label" => order.order_number, "ok" => true,
                       "reason" => success_reason(order, group) }
        end
        success += group.size
      rescue Shipping::BoxPacker::InvalidStatus => e
        group.each do |order|
          details << { "label" => order.order_number, "ok" => false, "reason" => e.message }
        end
        failure += group.size
      end
    end
    [ details, success, failure ]
  end

  def success_reason(order, group)
    reason = "#{order.shipment_boxes.count}箱に分割"
    reason += "（同一出荷先の#{group.size}注文を同梱）" if group.size > 1
    reason
  end
end
