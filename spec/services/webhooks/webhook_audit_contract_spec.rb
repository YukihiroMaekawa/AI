# frozen_string_literal: true

require "rails_helper"

# Webhook発火・監査記録の契約検証（ロンドン派、テスト点検7）。
# 発火側（モデルコールバック・業務サービス）が、正しいイベント名・対象・
# 内容で共通窓口（Webhooks::Dispatcher / AuditLog.record!）を呼ぶことを検証する。
# 配送レコード作成・enqueue・ペイロード組み立て・監査行の保存そのものは
# Webhooks::Dispatcher / Webhooks::Payload / AuditLog のspecが担保し、
# after_commit の配線は webhook_dispatcher_spec の統合テスト数件で担保する。
RSpec.describe "Webhook and audit firing contracts" do
  describe "webhook firing" do
    before do
      allow(Webhooks::Dispatcher).to receive(:dispatch_event)
      allow(Webhooks::Dispatcher).to receive(:call)
    end

    it "model CRUD fires created/updated/deleted events with the record" do
      product = create_product(code: "WHC-001", name: "契約商品", category: "テスト",
                                weight_grams: 100, packing_type: "small").product
      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("product.created", product)

      product.update!(name: "契約商品（更新）")
      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("product.updated", product)

      product.destroy!
      expect(Webhooks::Dispatcher).to have_received(:call)
        .with(event: "product.deleted",
              data: hash_including(code: "WHC-001"),
              subject_label: kind_of(String))
    end

    it "order cancel fires order.cancelled, not order.updated" do
      product = create_product(code: "WHC-002")
      order = create_order_with_line(order_number: "WHC-ORD-001", product: product, quantity: 1)

      order.update!(status: "cancelled")

      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("order.cancelled", order)
      expect(Webhooks::Dispatcher).not_to have_received(:dispatch_event)
        .with("order.updated", anything)
    end

    it "order content update fires order.updated but status-only transition does not" do
      product = create_product(code: "WHC-003")
      order = create_order_with_line(order_number: "WHC-ORD-002", product: product, quantity: 1)

      order.update!(recipient_name: "変更後太郎")
      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("order.updated", order).once

      order.update_with_lines({}, [ { product_variant_id: product.id, quantity: 5 } ])
      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("order.updated", order).twice

      order.update!(status: "allocated")
      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("order.updated", order).twice
    end

    it "business services fire their events with the subject" do
      stocked = create_stocked_product(code: "WHC-005", quantity: 10)
      order = create_order_with_line(order_number: "WHC-ORD-004",
                                     product: stocked[:product], quantity: 2)
      Orders::OrderAllocator::Allocate.new(order, warehouse: stocked[:warehouse]).call
      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("allocation.created", order)

      Shipping::BoxPacker.new(order.reload).call
      box = order.reload.shipment_boxes.sole
      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("packing.completed", order, packing_run: box.packing_run)

      Dir.mktmpdir do |dir|
        Shipping::SlipExporter.new(box.packing_run, root_dir: dir).call
      end
      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("slip_export.completed", box.packing_run)

      allocation = order.allocations.sole
      result = Shipping::InspectionVerifier::Verify.new(box).call(allocation.qr_payload, stocked[:shelf].qr_payload)
      expect(result[:result]).to eq("ok")
      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("inspection.completed", allocation)

      Shipping::BoxShipper.new(box.reload).call
      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("shipment.completed", box)
    end

    it "stock internal updates from allocation do not fire stock.updated" do
      stocked = create_stocked_product(code: "WHC-004", quantity: 10)
      order = create_order_with_line(order_number: "WHC-ORD-003",
                                     product: stocked[:product], quantity: 3)

      Orders::OrderAllocator::Allocate.new(order, warehouse: stocked[:warehouse]).call

      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("allocation.created", order)
      expect(Webhooks::Dispatcher).not_to have_received(:dispatch_event)
        .with("stock.updated", anything)

      # 在庫そのものの編集（数量変更）は発火する
      stocked[:stock].update!(quantity: 20)
      expect(Webhooks::Dispatcher).to have_received(:dispatch_event)
        .with("stock.updated", stocked[:stock])
    end
  end

  describe "audit recording" do
    before do
      allow(AuditLog).to receive(:record!)
    end

    def in_screen_context(&block)
      AuditContext.set(channel: "screen", feature: "products", action: "create",
                       ip_address: "192.0.2.1", http_method: "POST", path: "/products", &block)
    end

    it "records created/updated/deleted with channel, feature, subject and changes" do
      product = nil
      in_screen_context do
        product = create_product(code: "AUC-001", name: "監査商品", category: "テスト",
                                  weight_grams: 100, packing_type: "small").product
      end
      expect(AuditLog).to have_received(:record!).with(
        hash_including(channel: "screen", feature: "products", action: "created",
                       subject: product, ip_address: "192.0.2.1",
                       changes: hash_including("code" => [ nil, "AUC-001" ]))
      )

      in_screen_context { product.update!(name: "監査商品（更新）") }
      expect(AuditLog).to have_received(:record!).with(
        hash_including(action: "updated", subject: product,
                       changes: hash_including("name" => [ "監査商品", "監査商品（更新）" ]))
      )

      in_screen_context { product.destroy! }
      expect(AuditLog).to have_received(:record!).with(
        hash_including(action: "deleted", subject: nil,
                       subject_type: "Product", subject_id: product.id,
                       changes: hash_including("code" => [ "AUC-001", nil ]))
      )
    end

    it "does not record without an audit context" do
      create_product(code: "AUC-002", name: "文脈なし商品", category: "テスト",
                     weight_grams: 100, packing_type: "small")

      expect(AuditLog).not_to have_received(:record!)
    end
  end
end
