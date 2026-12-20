# frozen_string_literal: true

# ピッキングリストの集計: 箱割り番号（PackingRun）1回分の箱明細を
# 棚×商品×ロットで合算し、伝票ごとの内訳を併記できる形に組み立てる。
# 箱割りの詰め順（容積率順）とは無関係に、棚を回る作業順
# （ロケーションコード→棚コードの昇順）で並べる。
class Shipping::PickingListBuilder
  def initialize(packing_run)
    @packing_run = packing_run
  end

  # [{ location_code:, shelf_code:, shelf_label:, sku:, product_name:,
  #    lot_number:, expiry_date:, total_quantity:,
  #    slips: [{ slip_number:, quantity: }, ...] }, ...]
  def rows
    @rows ||= build_rows
  end

  def total_quantity
    rows.sum { |row| row[:total_quantity] }
  end

  private

  def build_rows
    grouped = {}
    box_items.each do |item|
      stock = item.allocation.stock
      row = grouped[stock.id] ||= new_row(stock)
      row[:total_quantity] += item.quantity
      add_slip(row, item)
    end
    insert_items.each do |item|
      variant = item.product_registry.product_variant
      row = grouped[[ :insert, item.product_registry_id ]] ||= new_insert_row(variant)
      row[:total_quantity] += item.quantity
      add_slip(row, item)
    end
    grouped.values
           .map { |row| finalize(row) }
           .sort_by { |row| sort_key(row) }
  end

  def box_items
    ShipmentBoxItem
      .joins(:shipment_box)
      .where(shipment_boxes: { packing_run_id: @packing_run.id })
      .includes(:shipment_box, allocation: { stock: [ { product_variant: [ :product, :product_registry ] }, { shelf: :location } ] })
  end

  def insert_items
    ShipmentBoxInsert
      .joins(:shipment_box)
      .where(shipment_boxes: { packing_run_id: @packing_run.id })
      .includes(:shipment_box, product_registry: { product_variant: :product })
  end

  # 集計キー（在庫行 = 商品×棚×ロット）ごとの行の器
  def new_row(stock)
    shelf = stock.shelf
    {
      location_code: shelf.location.code,
      shelf_code: shelf.code,
      shelf_label: shelf.full_label,
      sku: stock.product_variant.sku,
      product_name: stock.product_variant.product_name,
      lot_number: stock.lot_number,
      expiry_date: stock.expiry_date,
      insert_item: false,
      total_quantity: 0,
      slips_by_number: Hash.new(0)
    }
  end

  def new_insert_row(variant)
    {
      location_code: "",
      shelf_code: "",
      shelf_label: "同梱物",
      sku: variant.sku,
      product_name: variant.product_name,
      color: variant.color,
      size: variant.size,
      lot_number: nil,
      expiry_date: nil,
      insert_item: true,
      total_quantity: 0,
      slips_by_number: Hash.new(0)
    }
  end

  def add_slip(row, item)
    row[:slips_by_number][item.shipment_box.slip_number] += item.quantity
  end

  def finalize(row)
    slips = row.delete(:slips_by_number)
               .sort_by { |slip_number, _quantity| slip_number }
               .map { |slip_number, quantity| { slip_number: slip_number, quantity: quantity } }
    row.merge(slips: slips)
  end

  # 棚順（ロケーション→棚）を主キーに、同じ棚では商品・賞味期限（なしは最後）・ロット順
  def sort_key(row)
    [ row[:insert_item] ? 1 : 0, row[:location_code], row[:shelf_code], row[:sku],
      row[:expiry_date] ? 0 : 1, row[:expiry_date] || Date.new(9999, 12, 31),
      row[:lot_number].to_s ]
  end
end
