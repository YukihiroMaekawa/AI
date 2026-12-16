# frozen_string_literal: true

# 箱（伝票）の明細行を画面共通の形に整える。
# 共通部は AllocationSerializer.base に箱内数量を反映したもの。
# SKU・検品状態など画面固有の項目はブロックで各行に merge する
# （ブロックには item, allocation, AllocationSerializer が渡る）。
class BoxLinesSerializer
  def initialize(box)
    @box = box
  end

  def lines
    items.map do |item|
      alloc = item.allocation
      serializer = AllocationSerializer.new(alloc)
      line = serializer.base.merge(quantity: item.quantity)
      block_given? ? line.merge(yield(item, alloc, serializer)) : line
    end
  end

  private

  def items
    @box.items.includes(allocation: { stock: [ { product_variant: [ :product, :product_registry ] }, { shelf: :location } ] })
  end
end
