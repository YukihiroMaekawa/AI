# frozen_string_literal: true

# 顧客へのメール通知（マーケティング配信）。
# 配信単位（件名・本文・セグメント条件）と、顧客ごとの送信履歴を分ける。
class CreateCustomerMailCampaigns < ActiveRecord::Migration[8.1]
  def change
    create_table :customer_mail_campaigns do |t|
      t.string :subject, null: false
      t.text :body, null: false
      # 宛先抽出に使ったセグメント条件（再現・確認用）
      t.jsonb :segment_conditions, default: {}, null: false
      t.references :batch_run, foreign_key: true

      t.timestamps
    end

    create_table :customer_mail_deliveries do |t|
      t.references :customer_mail_campaign, null: false, foreign_key: true
      t.references :customer, null: false, foreign_key: true
      # 送信時点の宛先（顧客マスターのメール変更後も履歴を追えるようにする）
      t.string :email, null: false
      t.string :status, default: "queued", null: false
      t.datetime :sent_at
      t.text :error_message

      t.timestamps

      t.index [ :customer_mail_campaign_id, :customer_id ],
              unique: true, name: "index_customer_mail_deliveries_unique_recipient"
    end
  end
end
