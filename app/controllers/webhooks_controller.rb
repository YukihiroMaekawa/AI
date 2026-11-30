# frozen_string_literal: true

# Webhook 管理画面。購読先の登録・編集・削除、シークレットの再発行、
# 送信履歴（配送と試行）の確認を行う。
class WebhooksController < ApplicationController
  before_action :set_webhook, only: %i[show edit update destroy regenerate_secret]

  def index
    webhooks = Webhook.order(:id)
    render inertia: "webhooks/index", props: {
      webhooks: webhooks.map { |webhook| serialize_summary(webhook) }
    }
  end

  def show
    deliveries = @webhook.webhook_deliveries
                  .includes(:webhook_delivery_attempts)
                  .order(created_at: :desc).limit(50)
    render inertia: "webhooks/show", props: {
      webhook: serialize_detail(@webhook),
      deliveries: deliveries.map { |delivery| serialize_delivery(delivery) }
    }
  end

  def new
    render inertia: "webhooks/new", props: {
      webhook: { name: "", url: "", enabled: true, events: [] },
      event_groups: WebhookEventCatalog.grouped
    }
  end

  def create
    webhook = Webhook.new(webhook_params)
    if webhook.save
      redirect_to webhook_path(webhook)
    else
      redirect_with_errors(new_webhook_path, webhook)
    end
  end

  def edit
    render inertia: "webhooks/edit", props: {
      webhook: serialize_form(@webhook),
      event_groups: WebhookEventCatalog.grouped
    }
  end

  def update
    if @webhook.update(webhook_params)
      redirect_to webhook_path(@webhook)
    else
      redirect_with_errors(edit_webhook_path(@webhook), @webhook)
    end
  end

  def destroy
    @webhook.destroy!
    redirect_to webhooks_path
  end

  def regenerate_secret
    @webhook.regenerate_secret!
    redirect_to webhook_path(@webhook)
  end

  private

  def set_webhook
    @webhook = Webhook.find(params[:id])
  end

  def webhook_params
    params.require(:webhook).permit(:name, :url, :enabled, events: [])
  end

  def serialize_summary(webhook)
    {
      id: webhook.id,
      name: webhook.name,
      url: webhook.url,
      enabled: webhook.enabled,
      events_count: webhook.events.size
    }
  end

  def serialize_form(webhook)
    {
      id: webhook.id,
      name: webhook.name,
      url: webhook.url,
      enabled: webhook.enabled,
      events: webhook.events,
      secret: webhook.secret
    }
  end

  def serialize_detail(webhook)
    serialize_form(webhook).merge(
      events_with_labels: webhook.events.map do |name|
        { name: name, label: WebhookEventCatalog.label_for(name) }
      end
    )
  end

  def serialize_delivery(delivery)
    {
      id: delivery.id,
      event: delivery.event,
      event_label: delivery.event_label,
      subject_label: delivery.subject_label,
      status: delivery.status,
      status_label: delivery.status_label,
      attempts_count: delivery.attempts_count,
      last_response_code: delivery.last_response_code,
      last_error: delivery.last_error,
      last_attempted_at: format_time(delivery.last_attempted_at),
      created_at: format_time(delivery.created_at),
      attempts: delivery.webhook_delivery_attempts.map { |attempt| serialize_attempt(attempt) }
    }
  end

  def serialize_attempt(attempt)
    {
      attempt_number: attempt.attempt_number,
      response_code: attempt.response_code,
      error_message: attempt.error_message,
      succeeded: attempt.succeeded,
      attempted_at: format_time(attempt.created_at)
    }
  end

  def format_time(time)
    time&.localtime&.strftime("%Y/%m/%d %H:%M:%S")
  end
end
