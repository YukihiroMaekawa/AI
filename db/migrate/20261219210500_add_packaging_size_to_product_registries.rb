class AddPackagingSizeToProductRegistries < ActiveRecord::Migration[8.1]
  def change
    add_column :product_registries, :packaging_size, :integer, null: false, default: 100
    add_check_constraint :product_registries, "packaging_size IN (80, 100, 200)",
                         name: "product_registries_packaging_size_valid"
  end
end
