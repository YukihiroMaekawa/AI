# frozen_string_literal: true

# 請求管理画面（仕入先への支払い通知の一覧・発行・詳細・取消）。
# 締め期間の計算と発行可否の判定は Billing::PaymentNoticeIssuer が持ち、
# ここはパラメータ解釈・呼び出し・応答整形だけを行う。
class SupplierPaymentNoticesController < ApplicationController
  before_action :set_notice, only: %i[show cancel]

  def index
    notices, pagination = paginate(
      SupplierPaymentNotice.filtered(**filter_params_for(SupplierPaymentNotice))
    )
    render inertia: "supplier_payment_notices/index", props: {
      notices: notices.map { |notice| SupplierPaymentNoticeSerializer.new(notice).base },
      pagination: pagination,
      suppliers: supplier_options,
      statuses: SupplierPaymentNotice.status_options,
      filters: filter_params_for(SupplierPaymentNotice),
      # 発行の対象月は当月を既定にする（締め日を過ぎた仕入先から発行できる）
      default_target_month: Time.zone.today.strftime("%Y-%m")
    }
  end

  def show
    render inertia: "supplier_payment_notices/show", props: {
      notice: SupplierPaymentNoticeSerializer.new(@notice).with_lines
    }
  end

  # 支払い通知の発行（仕入先未指定なら全仕入先分）
  def create
    supplier = target_supplier
    return redirect_unknown_supplier if params[:supplier_id].present? && supplier.nil?

    result = Billing::PaymentNoticeIssuer.call(target_month: params[:target_month],
                                               supplier: supplier)
    return redirect_with_issue_error if result.issued.empty?

    redirect_to supplier_payment_notices_path, notice: issue_notice(result)
  rescue Billing::InvalidOperation => e
    redirect_to supplier_payment_notices_path, inertia: { errors: { base: e.message } }
  end

  # 取消（取消後は同じ締め日で再発行できる）
  def cancel
    Billing::PaymentNoticeCanceller.call(notice: @notice)
    redirect_to supplier_payment_notice_path(@notice)
  rescue Billing::InvalidOperation => e
    redirect_to supplier_payment_notice_path(@notice),
                inertia: { errors: { base: e.message } }
  end

  private

  def set_notice
    @notice = SupplierPaymentNotice.includes(:supplier_payment_notice_lines)
                                   .find(params[:id])
  end

  def target_supplier
    return nil if params[:supplier_id].blank?

    Supplier.find_by(id: params[:supplier_id])
  end

  # 仕入先選択肢（締め日も分かるようラベルに含める）
  def supplier_options
    Supplier.ordered.map do |supplier|
      { id: supplier.id, label: "#{supplier.label}（締め日: #{supplier.closing_day_label}）" }
    end
  end

  def redirect_unknown_supplier
    redirect_to supplier_payment_notices_path,
                inertia: { errors: { base: "指定された仕入先が見つかりません" } }
  end

  def redirect_with_issue_error
    redirect_to supplier_payment_notices_path,
                inertia: { errors: { base: "発行できる支払い通知がありません" \
                                           "（対象期間に完了した発注がないか、発行済みです）" } }
  end

  def issue_notice(result)
    notice = "支払い通知を#{result.issued.size}件発行しました"
    return notice if result.skipped_count.zero?

    "#{notice}（#{result.skipped_count}件は締め日前・仕入れなし・発行済みのため見送りました）"
  end
end
