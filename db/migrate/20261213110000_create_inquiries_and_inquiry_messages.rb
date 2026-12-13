# frozen_string_literal: true

# 問い合わせ管理。受け付けは画面登録のみで、問い合わせごとに
# チャット形式のスレッド（inquiry_messages）を持つ。
# 関連注文は任意で、注文が削除されたら紐付けだけ外す（履歴は残す）。
class CreateInquiriesAndInquiryMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :inquiries do |t|
      t.string :subject, null: false
      t.string :customer_name, null: false
      t.string :customer_contact
      # delivery（配送について）/ product（商品について）/
      # return_exchange（返品・交換）/ other（その他）
      t.string :category, null: false
      # unhandled（未対応）/ in_progress（対応中）/ completed（完了）
      t.string :status, null: false, default: "unhandled"
      t.references :order, foreign_key: { on_delete: :nullify }

      t.timestamps
    end
    add_index :inquiries, [ :status, :updated_at ]

    create_table :inquiry_messages do |t|
      t.references :inquiry, null: false, foreign_key: true
      # customer（問い合わせ元）/ staff（対応者）
      t.string :sender_type, null: false
      t.text :body, null: false

      t.timestamps
    end
  end
end
