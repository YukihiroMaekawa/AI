# frozen_string_literal: true

require "rails_helper"

# 問い合わせのステータス遷移・分類・注文紐付け・絞り込みのスペック。
RSpec.describe Inquiry do
  def create_inquiry!(attrs = {})
    Inquiry.create!({
      subject: "荷物が届きません", customer_name: "山田太郎",
      customer_contact: "090-0000-0001", category: "delivery"
    }.merge(attrs))
  end

  describe "登録" do
    it "既定のステータスは未対応で、分類ラベルを持つ" do
      inquiry = create_inquiry!
      expect(inquiry).to be_unhandled
      expect(inquiry.status_label).to eq("未対応")
      expect(inquiry.category_label).to eq("配送について")
    end

    it "件名と問い合わせ元氏名は必須" do
      inquiry = Inquiry.new(subject: "", customer_name: "", category: "other")
      expect(inquiry).not_to be_valid
      expect(inquiry.errors[:subject]).to be_present
      expect(inquiry.errors[:customer_name]).to be_present
    end

    it "固定分類以外は登録できない" do
      inquiry = Inquiry.new(subject: "件名", customer_name: "山田", category: "unknown")
      expect(inquiry).not_to be_valid
    end
  end

  describe "ステータス遷移" do
    it "未対応→対応中→完了の順に進む" do
      inquiry = create_inquiry!
      inquiry.start!
      expect(inquiry.reload).to be_in_progress
      inquiry.complete!
      expect(inquiry.reload).to be_completed
    end

    it "未対応から直接完了にはできない" do
      inquiry = create_inquiry!
      expect { inquiry.complete! }.to raise_error(ActiveRecord::RecordInvalid)
      expect(inquiry.reload).to be_unhandled
    end

    it "対応中から未対応へ戻せる" do
      inquiry = create_inquiry!
      inquiry.start!
      inquiry.mark_unhandled!
      expect(inquiry.reload).to be_unhandled
    end

    it "完了から対応中へ再開できる" do
      inquiry = create_inquiry!
      inquiry.start!
      inquiry.complete!
      inquiry.reopen!
      expect(inquiry.reload).to be_in_progress
    end

    it "完了で完了日時を記録し、再開で消す" do
      inquiry = create_inquiry!
      expect(inquiry.completed_at).to be_nil
      inquiry.start!
      inquiry.complete!
      expect(inquiry.reload.completed_at).to be_present
      inquiry.reopen!
      expect(inquiry.reload.completed_at).to be_nil
    end

    it "完了からは対応開始・完了・未対応戻しができない" do
      inquiry = create_inquiry!
      inquiry.start!
      inquiry.complete!
      expect { inquiry.start! }.to raise_error(ActiveRecord::RecordInvalid)
      expect { inquiry.complete! }.to raise_error(ActiveRecord::RecordInvalid)
      expect { inquiry.mark_unhandled! }.to raise_error(ActiveRecord::RecordInvalid)
    end

    it "操作可否フラグがステータスで切り替わる" do
      inquiry = create_inquiry!
      expect([ inquiry.startable?, inquiry.completable?,
               inquiry.returnable_to_unhandled?, inquiry.reopenable? ])
        .to eq([ true, false, false, false ])
      inquiry.start!
      expect([ inquiry.startable?, inquiry.completable?,
               inquiry.returnable_to_unhandled?, inquiry.reopenable? ])
        .to eq([ false, true, true, false ])
      inquiry.complete!
      expect([ inquiry.startable?, inquiry.completable?,
               inquiry.returnable_to_unhandled?, inquiry.reopenable? ])
        .to eq([ false, false, false, true ])
    end
  end

  describe "関連注文の紐付け" do
    it "注文番号で紐付けできる" do
      inquiry = create_inquiry!(related_order_number: "ORD-2026-001")
      expect(inquiry.order).to eq(orders(:ord_001))
      expect(inquiry.related_order_number).to eq("ORD-2026-001")
    end

    it "存在しない注文番号はエラーになる" do
      inquiry = Inquiry.new(subject: "件名", customer_name: "山田", category: "other",
                            related_order_number: "ORD-XXXX")
      expect(inquiry).not_to be_valid
      expect(inquiry.errors[:related_order_number]).to eq([ "に該当する注文が見つかりません" ])
    end

    it "空欄なら紐付けなしで、更新で解除もできる" do
      inquiry = create_inquiry!(related_order_number: "ORD-2026-001")
      inquiry.update!(related_order_number: "")
      expect(inquiry.reload.order).to be_nil
    end

    it "注文が削除されても問い合わせは残り、紐付けだけ外れる" do
      inquiry = create_inquiry!(related_order_number: "ORD-2026-001")
      orders(:ord_001).destroy!
      expect(inquiry.reload.order).to be_nil
    end
  end

  describe "一覧の絞り込みと並び順" do
    it "ステータス・分類で絞り込める" do
      create_inquiry!(subject: "配送の件", category: "delivery")
      other = create_inquiry!(subject: "商品の件", category: "product")
      other.start!

      expect(Inquiry.filtered(status: "unhandled").map(&:subject)).to eq([ "配送の件" ])
      expect(Inquiry.filtered(category: "product").map(&:subject)).to eq([ "商品の件" ])
    end

    it "キーワードは件名・氏名・注文番号に部分一致する" do
      create_inquiry!(subject: "破損していました", related_order_number: "ORD-2026-002")
      create_inquiry!(subject: "別の件", customer_name: "佐藤花子")

      expect(Inquiry.filtered(keyword: "破損").count).to eq(1)
      expect(Inquiry.filtered(keyword: "佐藤").count).to eq(1)
      expect(Inquiry.filtered(keyword: "ORD-2026-002").count).to eq(1)
    end

    it "未対応→対応中→完了の順に、同じステータスでは最終更新の新しい順に並ぶ" do
      completed = create_inquiry!(subject: "完了分")
      completed.start!
      completed.complete!
      in_progress = create_inquiry!(subject: "対応中分")
      in_progress.start!
      old_unhandled = create_inquiry!(subject: "未対応・古い")
      new_unhandled = create_inquiry!(subject: "未対応・新しい")
      old_unhandled.update_column(:updated_at, 1.day.ago)

      expect(Inquiry.in_list_order.map(&:subject))
        .to eq([ "未対応・新しい", "未対応・古い", "対応中分", "完了分" ])
      expect(new_unhandled).to be_unhandled
    end
  end
end

RSpec.describe InquiryMessage do
  it "発言者ラベルを持ち、本文は必須" do
    inquiry = Inquiry.create!(subject: "件名", customer_name: "山田", category: "other")
    message = inquiry.inquiry_messages.create!(sender_type: "staff", body: "確認します")
    expect(message.sender_label).to eq("対応者")

    invalid = inquiry.inquiry_messages.build(sender_type: "customer", body: "")
    expect(invalid).not_to be_valid
  end

  it "発言を追加すると問い合わせの最終更新日時が進む" do
    inquiry = Inquiry.create!(subject: "件名", customer_name: "山田", category: "other")
    inquiry.update_column(:updated_at, 1.day.ago)
    inquiry.inquiry_messages.create!(sender_type: "customer", body: "追記です")
    expect(inquiry.reload.updated_at).to be > 1.hour.ago
  end
end
