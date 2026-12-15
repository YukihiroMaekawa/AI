# frozen_string_literal: true

require "rails_helper"

# 手書きフェイクの契約検証（ロンドン派、テスト点検8）。
# 状態の再現が必要で検証付きダブルに置き換えられないフェイクは、
# 実物と同じインターフェース・意味を持つことをここで検証する。
# フェイクが実物から乖離したら、利用側のspecではなくここが落ちる。
RSpec.describe "Hand-written fake contracts" do
  describe FakeRedis do
    subject(:fake) { described_class.new }

    it "exposes only methods that exist on the real Redis client" do
      %i[incr expire ttl get del eval].each do |method_name|
        expect(Redis.new).to respond_to(method_name)
        expect(fake).to respond_to(method_name)
      end
    end

    it "del removes the key and returns the deleted count, like Redis DEL" do
      fake.incr("key-a")
      expect(fake.del("key-a")).to eq(1)
      expect(fake.get("key-a")).to be_nil
      expect(fake.del("key-a")).to eq(0)
    end

    it "incr returns the incremented count per key, like Redis INCR" do
      expect(fake.incr("key-a")).to eq(1)
      expect(fake.incr("key-a")).to eq(2)
      expect(fake.incr("key-b")).to eq(1)
    end

    it "ttl is -1 without expiry and returns the expire seconds after EXPIRE" do
      expect(fake.ttl("key-a")).to eq(-1)

      expect(fake.expire("key-a", 60)).to be(true)
      expect(fake.ttl("key-a")).to eq(60)
    end
  end

  describe BrokenCacheStore do
    subject(:store) { described_class.new }

    it "is a real cache store whose reads miss and writes fail silently" do
      expect(store).to be_a(ActiveSupport::Cache::Store)
      expect(store.read("missing")).to be_nil
      expect(store.write("key", "value")).to be(false)
      expect(store.read("key")).to be_nil
      expect(store.delete("key")).to be(false)
      # fetch はミスとしてブロックを評価する（failsafe と同じ振る舞い）
      expect(store.fetch("key") { "computed" }).to eq("computed")
    end
  end
end
