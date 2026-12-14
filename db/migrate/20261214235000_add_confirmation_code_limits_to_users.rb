# frozen_string_literal: true

# 確認コードの再送制限用カウンタ。発行回数と、リンク単位で累積する
# 失敗回数を持つ（再送しても失敗回数はリセットしない）。
class AddConfirmationCodeLimitsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :confirmation_code_issue_count, :integer, default: 0, null: false
    add_column :users, :confirmation_code_total_attempts, :integer, default: 0, null: false
  end
end
