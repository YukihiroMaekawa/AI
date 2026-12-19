# frozen_string_literal: true

class AddTruckDispatchAssignmentsToShipmentBoxes < ActiveRecord::Migration[8.1]
  def change
    add_reference :shipment_boxes, :truck, foreign_key: { on_delete: :restrict }
    add_column :shipment_boxes, :visit_order, :integer
    add_index :shipment_boxes, [ :truck_id, :visit_order ]
    add_check_constraint :shipment_boxes,
                         "(truck_id IS NULL AND visit_order IS NULL) OR " \
                         "(truck_id IS NOT NULL AND visit_order > 0)",
                         name: "shipment_boxes_truck_visit_order_valid"
  end
end
