# frozen_string_literal: true

# 廃棄理由マスター。初期データとして「期限切れ」「破損」を用意する。
# 期限切れ理由は名称ではなくコード（expired）で判定する。
class CreateDisposalReasons < ActiveRecord::Migration[8.1]
  def up
    create_table :disposal_reasons do |t|
      t.string :code, null: false
      t.string :name, null: false

      t.timestamps
    end
    add_index :disposal_reasons, :code, unique: true

    execute <<~SQL
      INSERT INTO disposal_reasons (code, name, created_at, updated_at)
      VALUES ('expired', '期限切れ', NOW(), NOW()),
             ('damaged', '破損', NOW(), NOW())
    SQL
  end

  def down
    drop_table :disposal_reasons
  end
end
