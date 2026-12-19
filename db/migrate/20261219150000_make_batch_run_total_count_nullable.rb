# frozen_string_literal: true

# バッチの対象件数は、作成時（投入時点）には正確ではないため書かない。
# 実行時に対象を取った時点で各ジョブが書く。未確定（待機中）を
# 「対象0件」と区別できるよう NULL を許す。
class MakeBatchRunTotalCountNullable < ActiveRecord::Migration[8.1]
  def up
    change_column_default :batch_runs, :total_count, from: 0, to: nil
    change_column_null :batch_runs, :total_count, true
    # 待機中の既存バッチの件数は投入時点の値なので未確定に戻す
    execute "UPDATE batch_runs SET total_count = NULL WHERE status = 'queued'"
  end

  def down
    execute "UPDATE batch_runs SET total_count = 0 WHERE total_count IS NULL"
    change_column_null :batch_runs, :total_count, false
    change_column_default :batch_runs, :total_count, from: nil, to: 0
  end
end
