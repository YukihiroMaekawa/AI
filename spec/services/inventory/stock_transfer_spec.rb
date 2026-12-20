# frozen_string_literal: true

require "rails_helper"

# 在庫移動: 棚の在庫を別の棚へ移す。移動できるのは引当可能数
# （在庫数 − 引当済み数 − 期限切れ数）までで、集計（product_variant_stocks）は
# 両倉庫とも追随する。期限切れ数との組み合わせは
# stock_transfer_combinations_spec が担う
RSpec.describe Inventory::StockTransfer do
  # サブ倉庫にロケーションと棚を作って返す
  def build_sub_shelf(code: "001")
    location = Location.create!(warehouse: warehouses(:sub), code: "B#{code}", name: "サブロケ#{code}")
    Shelf.create!(location: location, code: code, name: "サブ棚")
  end

  describe "#call" do
    it "moves part of the quantity to an existing destination stock" do
      source = stocks(:a_001) # 商品A × 棚a001_001、在庫10
      destination = stocks(:a_002) # 商品A × 棚a001_002、在庫20

      result = Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a001_002), quantity: 4)

      expect(result).to eq(destination)
      expect(source.reload.quantity).to eq(6)
      expect(destination.reload.quantity).to eq(24)
    end

    it "accepts the full transferable quantity and leaves the source at the allocated quantity" do
      source = stocks(:a_001)
      source.update!(allocated_quantity: 3)

      Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a001_002), quantity: 7)

      expect(source.reload.quantity).to eq(3)
      expect(stocks(:a_002).reload.quantity).to eq(27)
    end

    it "rejects a quantity above the transferable quantity and changes nothing" do
      source = stocks(:a_001)
      source.update!(allocated_quantity: 3) # 移動可能は 10 - 3 = 7

      expect {
        Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a001_002), quantity: 8)
      }.to raise_error(Inventory::StockTransfer::ExceedsTransferable, /移動可能数は7個まで/)

      expect(source.reload.quantity).to eq(10)
      expect(stocks(:a_002).reload.quantity).to eq(20)
    end

    it "rejects when the transferable quantity changed after the proposal was checked" do
      source = stocks(:a_001)
      expected_transferable_quantity = source.allocatable_quantity
      source.update!(quantity: 9)

      expect {
        Inventory::StockTransfer.new(source).call(
          destination_shelf: shelves(:a001_002),
          quantity: 4,
          expected_transferable_quantity: expected_transferable_quantity
        )
      }.to raise_error(
        Inventory::StockTransfer::ExpectedTransferableChanged,
        "移動可能数が変更されています。提案を確認し直してください"
      )

      expect(source.reload.quantity).to eq(9)
      expect(stocks(:a_002).reload.quantity).to eq(20)
    end

    it "protects the allocated quantity: nothing can move when fully allocated" do
      source = stocks(:a_001)
      source.update!(allocated_quantity: 10)

      expect {
        Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a001_002), quantity: 1)
      }.to raise_error(Inventory::StockTransfer::ExceedsTransferable, /移動可能数は0個まで/)

      expect(source.reload.quantity).to eq(10)
      expect(stocks(:a_002).reload.quantity).to eq(20)
    end

    it "creates the destination stock when the shelf has none for the product" do
      source = stocks(:a_001)
      expect(Stock.find_by(product_variant: product_variants(:one), shelf: shelves(:a002_001))).to be_nil

      Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a002_001), quantity: 3)

      destination = Stock.find_by!(product_variant: product_variants(:one), shelf: shelves(:a002_001))
      expect(destination.quantity).to eq(3)
      expect(source.reload.quantity).to eq(7)
    end

    it "keeps the source record when its quantity reaches zero" do
      source = stocks(:b_001) # 商品B × 棚a002_001、在庫5

      Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a001_001), quantity: 5)

      expect(source.reload.quantity).to eq(0)
      expect(Stock.find_by(product_variant: product_variants(:two), shelf: shelves(:a001_001)).quantity).to eq(5)
    end

    it "syncs the product stock aggregates of both warehouses on a cross-warehouse move" do
      source = stocks(:a_001) # メイン倉庫、在庫10
      sub_shelf = build_sub_shelf

      Inventory::StockTransfer.new(source).call(destination_shelf: sub_shelf, quantity: 4)

      main_aggregate = ProductVariantStock.find_by!(product_variant: product_variants(:one), warehouse: warehouses(:main))
      sub_aggregate = ProductVariantStock.find_by!(product_variant: product_variants(:one), warehouse: warehouses(:sub))
      expect(main_aggregate.quantity).to eq(26) # 30 - 4
      expect(sub_aggregate.quantity).to eq(4)
      expect(source.reload.quantity).to eq(6)
    end

    it "rejects a move to the same shelf" do
      source = stocks(:a_001)

      expect {
        Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a001_001), quantity: 1)
      }.to raise_error(Inventory::StockTransfer::SameShelf, /同じ棚/)

      expect(source.reload.quantity).to eq(10)
    end

    it "rejects a missing destination shelf" do
      expect {
        Inventory::StockTransfer.new(stocks(:a_001)).call(destination_shelf: nil, quantity: 1)
      }.to raise_error(Inventory::StockTransfer::DestinationNotFound)
    end

    it "rejects invalid quantities" do
      source = stocks(:a_001)

      [ 0, -1, "abc", nil ].each do |quantity|
        expect {
          Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a001_002), quantity: quantity)
        }.to raise_error(Inventory::StockTransfer::InvalidQuantity)
      end
      expect(source.reload.quantity).to eq(10)
    end

    it "accepts a numeric string quantity" do
      source = stocks(:a_001)

      Inventory::StockTransfer.new(source).call(destination_shelf: shelves(:a001_002), quantity: "2")

      expect(source.reload.quantity).to eq(8)
    end

    it "rolls back the source decrement when creating the destination stock fails" do
      source = stocks(:a_001)
      # 移動先の棚が選択後に削除された状態を再現する。移動元の減算後に
      # 移動先の新規作成が検証（棚が存在しない）で失敗し、減算が巻き戻ることを確認する
      # （在庫はC2対象のため、モックではなく実DBの失敗で状態検証する）
      destination_shelf = build_sub_shelf(code: "099")
      destination_shelf.destroy!

      expect {
        Inventory::StockTransfer.new(source).call(destination_shelf: destination_shelf, quantity: 3)
      }.to raise_error(ActiveRecord::RecordInvalid, /Shelf must exist/)

      expect(source.reload.quantity).to eq(10)
    end
  end
end
