class AddShippingAttrsToProducts < ActiveRecord::Migration[8.1]
  def change
    add_column :products, :mail_delivery, :boolean, null: false, default: false
    add_column :products, :cool_delivery, :boolean, null: false, default: false
    # 容積率: 箱の容量を100としたときの1個が占める割合（1〜100、未設定可）
    add_column :products, :volume_rate, :integer
  end
end
