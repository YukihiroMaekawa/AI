# frozen_string_literal: true

# Webhook 管理画面。購読先の登録・編集・削除、シークレットの再発行、
# 送信履歴（配送と試行）の確認を行う。
# 表示用ハッシュの組み立ては WebhookSerializer が担う。
class WebhooksController < ApplicationController
  before_action :set_webhook, only: %i[show edit update destroy regenerate_secret]

  def index
    page_webhooks, pagination = paginate(Webhook.order(:id))
    render inertia: "webhooks/index", props: {
      webhooks: page_webhooks.map { |webhook| WebhookSerializer.new(webhook).summary },
      pagination: pagination
    }
  end

  def show
    deliveries = @webhook.webhook_deliveries
                  .includes(:webhook_delivery_attempts)
                  .order(created_at: :desc).limit(50)
    render inertia: "webhooks/show", props: {
      webhook: WebhookSerializer.new(@webhook).detail,
      pending_deliveries_count: @webhook.webhook_deliveries.pending.count,
      deliveries: deliveries.map { |delivery| WebhookSerializer.delivery(delivery) }
    }
  end

  def new
    render inertia: "webhooks/new", props: {
      webhook: { name: "", url: "", enabled: true, events: [] },
      event_groups: Webhooks::EventCatalog.grouped
    }
  end

  def create
    webhook = Webhook.new(webhook_params)
    return redirect_with_errors(new_webhook_path, webhook) unless webhook.save

    redirect_to webhook_path(webhook)
  end

  def edit
    render inertia: "webhooks/edit", props: {
      webhook: WebhookSerializer.new(@webhook).form,
      event_groups: Webhooks::EventCatalog.grouped
    }
  end

  def update
    return redirect_with_errors(edit_webhook_path(@webhook), @webhook) unless @webhook.update(webhook_params)

    redirect_to webhook_path(@webhook)
  end

  def destroy
    destroy_and_redirect(@webhook, webhooks_path)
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
end
