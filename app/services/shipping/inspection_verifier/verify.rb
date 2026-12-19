# frozen_string_literal: true

# 検品の照合と検品記録。伝票QRの引当が置かれている棚と、
# 読み取った棚QRの棚が一致したら検品済みにする。
# 戻り値は { result: "ok" | "ng", ok: Boolean, message: String } のハッシュで、
# 成功時のみ allocation_id を含む。
class Shipping::InspectionVerifier
  class Verify
    def initialize(box)
      @box = box
    end

    def call(slip_code, shelf_code)
      resolver = CodeResolver.new(@box)
      allocation = resolver.find_allocation(slip_code)
      shelf = resolver.find_shelf(shelf_code)

      if shelf.id != allocation.stock.shelf_id
        return { result: "ng", ok: false, message: "棚が一致しません" }
      end

      record_inspection!(allocation)
      stock = allocation.stock
      { result: "ok", ok: true,
        message: "検品OK: #{stock.product_variant.sku} / #{stock.shelf.location.code} 棚#{stock.shelf.code}",
        allocation_id: allocation.id }
    rescue VerificationError => e
      { result: "ng", ok: false, message: e.message }
    end

    private

    def record_inspection!(allocation)
      # 同時検品で Webhook が二重発火しないよう、引当行をロックしてから
      # 検品済みかどうかを確認し直す
      Allocation.transaction do
        allocation.lock!
        return if allocation.inspected?

        allocation.update!(inspected_at: Time.current)
        Webhooks::Dispatcher.dispatch_event("inspection.completed", allocation)
      end
    end
  end
end
