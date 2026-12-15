# frozen_string_literal: true

# 顧客へのメール通知（マーケティング配信）。
# セグメント条件で候補を絞り込み、選んだ顧客へ件名・本文を送る。
# 送信はバッチ化し、進捗はバッチ管理、結果は送信履歴で確認する。
class CustomerMailsController < ApplicationController
  # 候補一覧の表示上限（顧客コード順）。候補が大量にあっても props と
  # 画面が際限なく大きくならないよう、総件数と併せて返す。
  # 上限を超えた候補は画面に出ず送信対象にもならないため、
  # 条件を絞るよう画面で知らせる
  CANDIDATES_LIMIT = 100

  def index
    segment = Customers::CustomerSegment.new(segment_params)
    campaigns = CustomerMailCampaign.recent
                                    .includes(:customer_mail_deliveries)
                                    .limit(20)

    result = segment.candidates_with_total(limit: CANDIDATES_LIMIT)
    candidates = result[:candidates]
    rank_infos = Customers::CustomerRank.infos_for(candidates)
    render inertia: "customer_mails/index", props: {
      candidates: candidates.map { |customer|
        CustomerMailSerializer.candidate(customer, rank_info: rank_infos[customer.id])
      },
      candidates_total: result[:total],
      candidates_hidden_count: [ result[:total] - CANDIDATES_LIMIT, 0 ].max,
      conditions: segment.conditions,
      expiring_soon_days: PointLot::EXPIRING_SOON_DAYS,
      campaigns: campaigns.map { |campaign| CustomerMailSerializer.new(campaign).summary }
    }
  end

  def show
    campaign = CustomerMailCampaign.includes(customer_mail_deliveries: :customer)
                                   .find(params[:id])

    render inertia: "customer_mails/show", props: {
      campaign: CustomerMailSerializer.new(campaign).detail
    }
  end

  def create
    campaign = build_campaign
    # campaign 保存・バッチ開始（ジョブ投入）・batch_run 紐付けを
    # 1トランザクションにし、途中で失敗して送信されない孤児 campaign や、
    # 紐付け前にワーカーが拾う競合を防ぐ（GoodJob は同一DB書き込みのため
    # ジョブはコミット後に見える）。
    started = false
    CustomerMailCampaign.transaction do
      if campaign.save
        batch = BatchStarter.call(
          kind: "customer_mail", job: CustomerMailJob,
          total_count: campaign.recipients_count,
          input: { customer_mail_campaign_id: campaign.id }
        )
        campaign.update!(batch_run: batch)
        started = true
      end
    end
    if started
      redirect_to customer_mail_path(campaign),
                  notice: "メール通知をバッチで開始しました"
    else
      redirect_with_errors(customer_mails_path, campaign)
    end
  end

  private

  def segment_params
    params.permit(*Customers::CustomerSegment::CONDITIONS)
  end

  # 宛先は画面で選ばれた顧客のうち、メール登録があるものだけに絞る
  # （メール未登録はサーバー側でも対象外にする）。
  def build_campaign
    segment = Customers::CustomerSegment.new(params.permit(*Customers::CustomerSegment::CONDITIONS))
    campaign = CustomerMailCampaign.new(
      subject: params[:subject],
      body: params[:body],
      segment_conditions: segment.stored_conditions
    )
    recipients = Customer.where(id: Array(params[:customer_ids]).map(&:to_i))
                         .where.not(email: [ nil, "" ])
                         .order(:code)
    recipients.each do |customer|
      campaign.customer_mail_deliveries.build(customer: customer, email: customer.email)
    end
    campaign
  end
end
