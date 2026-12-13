# frozen_string_literal: true

# 入庫確定・入庫取消の画面と実行（入庫予定にネストした単一リソース）。
# 「予定」のときは明細ごとに棚を選ぶ確定画面、「入庫済」のときは
# 入庫実績の表示と取消ボタンを出す（注文の引当画面と同じパターン）。
# 業務処理は Inbound::InboundReceiver に委ね、ここはパラメータ解釈と応答だけを行う。
class InboundReceivingsController < ApplicationController
  before_action :set_schedule

  def show
    render inertia: "inbound_schedules/receiving", props: show_props
  end

  def create
    Inbound::InboundReceiver::Receive.new(@schedule).call(shelf_assignments, expiry_assignments)
    redirect_to inbound_schedules_path
  rescue Inbound::InboundReceiver::InvalidStatus, Inbound::InboundReceiver::ShelfNotSpecified,
         Inbound::InboundReceiver::ShelfOutOfWarehouse => e
    redirect_to inbound_schedule_receiving_path(@schedule),
                inertia: { errors: { base: e.message } }
  end

  def destroy
    Inbound::InboundReceiver::Cancel.new(@schedule).call
    redirect_to inbound_schedules_path
  rescue Inbound::InboundReceiver::InvalidStatus, Inbound::InboundReceiver::CancellationBlocked => e
    redirect_to inbound_schedule_receiving_path(@schedule),
                inertia: { errors: { base: e.message } }
  end

  private

  def set_schedule
    @schedule = InboundSchedule.find(params[:inbound_schedule_id])
  end

  def show_props
    props = {
      schedule: InboundScheduleSerializer.new(@schedule).base,
      mode: @schedule.status,
      lines: InboundScheduleSerializer.new(@schedule).receiving_lines
    }
    props[:shelf_options] = shelf_options if @schedule.pending?
    props
  end

  # 入庫予定の倉庫配下の棚だけを選択肢にする（ロケーション・棚コード順）
  def shelf_options
    Shelf.in_warehouse(@schedule.warehouse_id).ordered
         .map { |shelf| { id: shelf.id, label: shelf.full_label } }
  end

  # 明細ごとの棚指定 { 明細ID => 棚ID }。
  # フラットな JSON ボディは wrap_parameters で inbound_receiving 配下にも
  # 入るため、両方の形を受け付ける
  def shelf_assignments
    line_params.to_h { |line| [ line[:id].to_i, line[:shelf_id].presence&.to_i ] }
  end

  # 明細ごとの賞味期限 { 明細ID => Date }（未入力は nil = 期限なしロット）
  def expiry_assignments
    line_params.to_h { |line| [ line[:id].to_i, parse_date(line[:expiry_date]) ] }
  end

  def line_params
    source = params[:inbound_receiving].present? ? params[:inbound_receiving] : params
    source.permit(lines: [ :id, :shelf_id, :expiry_date ])[:lines] || []
  end

  def parse_date(value)
    return nil if value.blank?

    Date.parse(value.to_s)
  rescue Date::Error
    nil
  end
end
