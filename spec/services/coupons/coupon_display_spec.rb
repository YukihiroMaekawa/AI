# frozen_string_literal: true

require "rails_helper"

# クーポンの表示ラベル・検索・シリアライザー（金額C2ではない表示まわり）。
# 金額反映の組み合わせ検証は coupon_application_spec.rb。
RSpec.describe "coupon application to orders" do
  include CouponApplicationHelpers

  describe "表示ラベルと検索" do
    context "状態・期間・割引のラベル" do
      let(:future) do
        create_coupon(code: "CPN-FUTURE", starts_on: today + 1, ends_on: today + 10,
                      link: false)
      end
      let(:ended) do
        create_coupon(code: "CPN-ENDED", starts_on: today - 10, ends_on: today - 1,
                      link: false)
      end
      let(:active) do
        create_coupon(code: "CPN-ACTIVE", discount_type: "percentage",
                      discount_value: 10, link: false)
      end

      it "開始前・終了・利用可能の状態ラベルを返す" do
        expect(future.status_label).to eq("開始前")
        expect(ended.status_label).to eq("終了")
        expect(active.status_label).to eq("利用可能")
      end

      it "期間ラベルは終了日があれば範囲、無ければ無期限と返す" do
        expect(future.period_label).to eq("#{(today + 1).iso8601} 〜 #{(today + 10).iso8601}")
        expect(active.period_label).to include("無期限")
      end

      it "割引ラベルを返し、顧客が無い場合は対象外・未利用とする" do
        expect(active.discount_label).to eq("10%引き")
        expect(active.eligible_customer?(nil)).to be(false)
        expect(active.used_by?(nil)).to be(false)
      end
    end

    it "番号と名称で検索できる" do
      create_coupon(code: "CPN-SEARCH", link: false)
      create_coupon(code: "CPN-OTHER", link: false)

      expect(Coupon.search(code: "SEARCH").map(&:code)).to eq([ "CPN-SEARCH" ])
      expect(Coupon.search(name: "テスト").count).to eq(2)
      expect(Coupon.search.count).to eq(2)
    end

    it "シリアライザーが対象と期間の表示を返す" do
      no_target = create_coupon(code: "CPN-NONE", all_customers: false, link: false)
      with_end = create_coupon(code: "CPN-END", ends_on: today + 5, link: false)

      expect(CouponSerializer.new(no_target).base[:target_label]).to eq("対象顧客なし")
      expect(CouponSerializer.new(with_end).form[:ends_on]).to eq((today + 5).iso8601)
      expect(CouponSerializer.new(no_target).form[:ends_on]).to eq("")
    end
  end
end
