# frozen_string_literal: true

class Orders::RecordSaleAndPoints
  def self.call(order)
    Sales::SalesRecorder::RecordSale.call(order)
    Customers::CustomerPoints::Earn.call(order)
    Customers::CustomerPoints::ReconcileReturnRevocation.call(order)
  end
end
