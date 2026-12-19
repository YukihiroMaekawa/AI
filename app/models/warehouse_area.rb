# frozen_string_literal: true

class WarehouseArea < ApplicationRecord
  include AuditLoggable

  belongs_to :warehouse
  belongs_to :area
end
