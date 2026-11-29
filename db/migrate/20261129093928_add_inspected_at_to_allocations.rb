class AddInspectedAtToAllocations < ActiveRecord::Migration[8.1]
  def change
    add_column :allocations, :inspected_at, :datetime
  end
end
