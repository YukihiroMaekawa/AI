# frozen_string_literal: true

# 引当明細1行の表示用ハッシュ組み立て。
# 引当・検品・伝票・出庫の各画面で共通するラベル類をここに集約する。
# 画面固有の項目は呼び出し側で merge して足す。
class AllocationSerializer
  def initialize(allocation)
    @allocation = allocation
    @stock = allocation.stock
  end

  def location_label
    @stock.shelf.location.label
  end

  def shelf_label
    "棚#{@stock.shelf.code}"
  end

  def sku
    @stock.product_variant.sku
  end

  def product_name
    @stock.product_variant.product_name
  end

  # 色・サイズの表示名（組み立ては ProductVariant#variant_label が正）
  def variant_label
    @stock.product_variant.variant_label
  end

  def product_label
    @stock.product_variant.sku_label
  end

  def quantity
    @allocation.quantity
  end

  def inspected
    @allocation.inspected?
  end

  # 全画面で共通する項目
  def base
    {
      location_label: location_label,
      shelf_label: shelf_label,
      quantity: quantity
    }
  end
end
