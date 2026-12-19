# frozen_string_literal: true

# 問い合わせ分析の対応時間（受付から完了まで）を正確に出すため、
# 完了日時を保持する。既存の完了済みは最終更新日時で埋める
# （完了後の発言追加でずれる可能性があるが、過去分はこれが最善の近似）。
class AddCompletedAtToInquiries < ActiveRecord::Migration[8.1]
  def up
    add_column :inquiries, :completed_at, :datetime
    execute <<~SQL
      UPDATE inquiries SET completed_at = updated_at WHERE status = 'completed'
    SQL
    add_index :inquiries, %i[status completed_at]
  end

  def down
    remove_index :inquiries, %i[status completed_at]
    remove_column :inquiries, :completed_at
  end
end
