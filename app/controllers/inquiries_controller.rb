# frozen_string_literal: true

# 問い合わせ管理画面（一覧・詳細・登録・編集・状態遷移）。
# 受け付けは画面登録のみで、やり取りは詳細画面のチャット形式
# スレッド（InquiryMessagesController）で積み上げる。
# 状態遷移の可否判定とエラー文言はモデル側が持つ。
class InquiriesController < ApplicationController
  # フォーム項目の正。wrap_parameters の include と permit で共用する。
  # wrap_parameters の include はモデル属性の代替になるため、フォームが送る
  # 全項目を列挙する。related_order_number と body はカラムではないので、
  # 含めないと params[:inquiry] から落ちてしまう（body は登録時のみ使う）
  FORM_FIELDS = %i[subject customer_name customer_contact category related_order_number].freeze

  wrap_parameters :inquiry, include: [ *FORM_FIELDS, :body ]

  before_action :set_inquiry, only: %i[show edit update start complete mark_unhandled reopen]

  def index
    page_inquiries, pagination = paginate(
      Inquiry.filtered(**filter_params_for(Inquiry)).in_list_order
    )

    render inertia: "inquiries/index", props: {
      inquiries: page_inquiries.map { |inquiry| serialize(inquiry).base },
      pagination: pagination,
      statuses: Inquiry.status_options,
      categories: Inquiry.category_options,
      unhandled_count: Inquiry.unhandled.count,
      filters: filter_params_for(Inquiry)
    }
  end

  def show
    render inertia: "inquiries/show", props: {
      inquiry: serialize(@inquiry).with_messages,
      sender_types: InquiryMessage.sender_type_options,
      # AI返信下書きの可否（キー未設定時は画面で無効表示する）
      reply_draft_enabled: AiAssistant::GeminiClient.enabled?
    }
  end

  def new
    render inertia: "inquiries/new", props: {
      inquiry: {
        subject: "", customer_name: "", customer_contact: "",
        category: "other", related_order_number: "", body: ""
      },
      categories: Inquiry.category_options
    }
  end

  # 登録時は最初の発言（問い合わせ元）を本文から作る
  def create
    inquiry = Inquiry.new(inquiry_params)
    inquiry.inquiry_messages.build(sender_type: "customer", body: params.dig(:inquiry, :body))
    return redirect_with_errors(new_inquiry_path, inquiry) unless inquiry.save

    redirect_to inquiry_path(inquiry)
  end

  def edit
    render inertia: "inquiries/edit", props: {
      inquiry: serialize(@inquiry).base,
      categories: Inquiry.category_options
    }
  end

  def update
    return redirect_with_errors(edit_inquiry_path(@inquiry), @inquiry) unless @inquiry.update(inquiry_params)

    redirect_to inquiry_path(@inquiry)
  end

  # 未対応→対応中
  def start
    transition { @inquiry.start! }
  end

  # 対応中→完了
  def complete
    transition { @inquiry.complete! }
  end

  # 対応中→未対応
  def mark_unhandled
    transition { @inquiry.mark_unhandled! }
  end

  # 完了→対応中（再開）
  def reopen
    transition { @inquiry.reopen! }
  end

  private

  def set_inquiry
    @inquiry = Inquiry.includes(:order, :inquiry_messages).find(params[:id])
  end

  # 状態遷移の共通処理（可否判定とエラー文言はモデル側が持つ）
  def transition
    yield
    redirect_to inquiry_path(@inquiry)
  rescue ActiveRecord::RecordInvalid
    redirect_to inquiry_path(@inquiry),
                inertia: { errors: { base: @inquiry.errors[:base].first } }
  end

  def inquiry_params
    params.require(:inquiry).permit(*FORM_FIELDS)
  end

  def serialize(inquiry)
    InquirySerializer.new(inquiry)
  end
end
