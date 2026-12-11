# frozen_string_literal: true

class AddHandlingFlagsToProducts < ActiveRecord::Migration[8.1]
  def change
    # 割れ物フラグ（伝票表示のみ。同梱ルールには影響しない）
    add_column :products, :fragile, :boolean, null: false, default: false
    # 危険物フラグ（通常品と同梱せず、危険物同士だけで箱を作る）
    add_column :products, :hazardous, :boolean, null: false, default: false
  end
end
