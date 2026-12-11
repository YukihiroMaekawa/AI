# frozen_string_literal: true

# 返品の在庫戻しに必要な列を追加する。
# - shipment_returns.restocked_at: 在庫戻しの実行日時（未実行は nil）
# - shipment_box_items.source_shelf_id / source_expiry_date:
#   箱割り時点での引当元（元の棚・賞味期限）のスナップショット。
#   返品の在庫戻しで「元の棚・元のロット」を特定するために使う。
#   在庫行そのものは賞味期限の編集や削除で変わり得るため、箱明細側に残す。
class AddReturnRestockColumns < ActiveRecord::Migration[8.1]
  def up
    add_column :shipment_returns, :restocked_at, :datetime
    add_reference :shipment_box_items, :source_shelf, foreign_key: { to_table: :shelves }
    add_column :shipment_box_items, :source_expiry_date, :date

    # 既存の箱明細は引当元の在庫から元の棚・賞味期限を補う
    execute <<~SQL
      UPDATE shipment_box_items
      SET source_shelf_id = stocks.shelf_id,
          source_expiry_date = stocks.expiry_date
      FROM allocations
      JOIN stocks ON stocks.id = allocations.stock_id
      WHERE allocations.id = shipment_box_items.allocation_id
    SQL

    change_column_null :shipment_box_items, :source_shelf_id, false
  end

  def down
    remove_column :shipment_box_items, :source_expiry_date
    remove_reference :shipment_box_items, :source_shelf, foreign_key: { to_table: :shelves }
    remove_column :shipment_returns, :restocked_at
  end
end
