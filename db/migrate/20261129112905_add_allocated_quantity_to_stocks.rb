class AddAllocatedQuantityToStocks < ActiveRecord::Migration[8.1]
  def up
    add_column :stocks, :allocated_quantity, :integer, null: false, default: 0

    # 既存の引当明細から引当済み数を集計して埋める
    execute <<~SQL
      UPDATE stocks
      SET allocated_quantity = COALESCE((
        SELECT SUM(allocations.quantity) FROM allocations
        WHERE allocations.stock_id = stocks.id
      ), 0)
    SQL
  end

  def down
    remove_column :stocks, :allocated_quantity
  end
end
