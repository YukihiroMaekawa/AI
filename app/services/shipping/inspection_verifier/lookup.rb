# frozen_string_literal: true

# 伝票QRの読み取り値から対象の引当を特定する（検品ステップ1の対象表示用）。
# 検品記録はしない。成功時は { result: "ok", ok: true, allocation_id: }、
# 失敗時は Verify と同じエラーハッシュを返す。
class Shipping::InspectionVerifier
  class Lookup
    def initialize(box)
      @box = box
    end

    def call(slip_code)
      allocation = CodeResolver.new(@box).find_allocation(slip_code)
      { result: "ok", ok: true, allocation_id: allocation.id }
    rescue VerificationError => e
      { result: "ng", ok: false, message: e.message }
    end
  end
end
