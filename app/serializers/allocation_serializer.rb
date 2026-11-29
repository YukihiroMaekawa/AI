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
    "#{@stock.shelf.location.code} #{@stock.shelf.location.name}"
  end

  def shelf_label
    "棚#{@stock.shelf.code}"
  end

  def product_code
    @stock.product.code
  end

  def product_name
    @stock.product.name
  end

  def product_label
    @stock.product.label
  end

  def quantity
    @allocation.quantity
  end

  def inspected
    @allocation.inspected_at.present?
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
