# frozen_string_literal: true

class InboundSchedulesController < ApplicationController
  # wrap_parameters の include はモデル属性の代替になるため、フォームが送る
  # 全項目を列挙する。lines は InboundSchedule のカラムではないので、
  # 含めないと params[:inbound_schedule] から明細が落ちてしまう
  wrap_parameters :inbound_schedule, include: [ :schedule_number, :supplier_id,
                                                :warehouse_id, :scheduled_date, :lines ]

  def index
    page_schedules, pagination = paginate(filtered_schedules.order(:scheduled_date, :schedule_number))

    render inertia: "inbound_schedules/index", props: {
      schedules: page_schedules.map { |schedule| serialize(schedule) },
      pagination: pagination,
      suppliers: Supplier.labeled_options,
      warehouses: Warehouse.labeled_options,
      products: Product.labeled_options,
      statuses: InboundSchedule.status_options,
      filters: filter_params
    }
  end

  def new
    render inertia: "inbound_schedules/new", props: {
      schedule: {
        schedule_number: "", supplier_id: "", warehouse_id: "", scheduled_date: "",
        lines: [ { product_id: "", quantity: 1 } ]
      },
      **form_options
    }
  end

  def create
    schedule = InboundSchedule.new(header_params)
    schedule.build_lines(line_params)
    if schedule.save
      redirect_to inbound_schedules_path
    else
      redirect_with_errors(new_inbound_schedule_path, schedule)
    end
  end

  def edit
    schedule = InboundSchedule.find(params[:id])
    return redirect_not_editable(schedule) unless schedule.editable?

    render inertia: "inbound_schedules/edit", props: {
      schedule: serialize(schedule).merge(
        lines: schedule.inbound_schedule_lines.map { |line|
          { product_id: line.product_id, quantity: line.quantity }
        }
      ),
      **form_options
    }
  end

  def update
    schedule = InboundSchedule.find(params[:id])
    schedule.update_with_lines(header_params.except(:schedule_number), line_params)
    redirect_to inbound_schedules_path
  rescue ActiveRecord::RecordInvalid
    redirect_with_errors(edit_inbound_schedule_path(schedule), schedule)
  end

  def destroy
    destroy_and_redirect(InboundSchedule.find(params[:id]), inbound_schedules_path)
  end

  private

  def header_params
    params.require(:inbound_schedule).permit(:schedule_number, :supplier_id,
                                             :warehouse_id, :scheduled_date)
  end

  # 明細パラメータ [{ product_id:, quantity: }, ...]
  # （正規化は InboundSchedule.normalize_lines）
  def line_params
    raw = params.require(:inbound_schedule).permit(lines: [ :product_id, :quantity ])[:lines] || []
    InboundSchedule.normalize_lines(raw)
  end

  def form_options
    {
      suppliers: Supplier.labeled_options,
      warehouses: Warehouse.labeled_options,
      products: Product.labeled_options
    }
  end

  def filtered_schedules
    InboundSchedule.filtered(**filter_params)
  end

  def filter_params
    {
      schedule_number: params[:schedule_number] || "",
      supplier_id: params[:supplier_id] || "",
      warehouse_id: params[:warehouse_id] || "",
      product_id: params[:product_id] || "",
      status: params[:status] || "",
      scheduled_from: params[:scheduled_from] || "",
      scheduled_to: params[:scheduled_to] || ""
    }
  end

  def serialize(schedule)
    InboundScheduleSerializer.new(schedule).with_lines
  end

  # 入庫済みの入庫予定は編集画面を開けない（更新・削除のガードはモデル側）
  def redirect_not_editable(schedule)
    redirect_to inbound_schedules_path,
                inertia: { errors: { base: "入庫済みの入庫予定は編集できません" } }
  end
end
