// このファイルは自動生成です。手で編集しないでください。
// 正は app/serializers/*.rb（画面用シリアライザ）で、
// `bin/rails serializer_types:generate` で再生成します。
// 生成漏れは spec/unit/serializer_type_generator_spec.rb が検知します。

export type AbcAnalysisRow = {
  product_code: string
  product_name: string
  shipped_quantity: number
  returned_quantity: number
  net_shipped_quantity: number
  share_percent: number
  cumulative_percent: number
  classification: string
  no_history: boolean
  storages: {
    warehouse_code: string
    warehouse_name: string
    location_code: string
    location_name: string
    location_priority: number
    shelf_code: string
    quantity: number
    label: string
  }[]
  suggestion: string | null
  suggestion_label: string | null
}

export type AbcAnalysisStorageRow = {
  warehouse_code: string
  warehouse_name: string
  location_code: string
  location_name: string
  location_priority: number
  shelf_code: string
  quantity: number
  label: string
}

export type AllocationBase = {
  location_label: string
  shelf_label: string
  quantity: number
}

export type AuditLogSummary = {
  id: number
  occurred_at: string
  channel: string
  channel_label: string
  feature: string
  feature_label: string
  action: string
  action_label: string
  subject_label: string | null
  ip_address: string | null
  user_label: string | null
  result: string
  result_label: string
  status_code: number | null
  changes: {
    field: string
    field_label: string
    before: unknown
    after: unknown
  }[]
  batch_run_id: number | null
  error: string | null
}

export type BatchRunSummary = {
  id: number
  kind: string
  kind_label: string
  status: string
  status_label: string
  running: boolean
  total_count: number
  success_count: number
  failure_count: number
  error_message: string | null
  created_at: string
  started_at: string | null
  finished_at: string | null
  duration_seconds: number | null
  details?: unknown[]
}

export type BoxLinesLines = (AllocationBase & Record<string, unknown>)[]

export type CouponBase = {
  id: number
  code: string
  name: string
  discount_type: string
  discount_type_label: string
  discount_value: number
  discount_label: string
  starts_on: string
  ends_on: string | null
  period_label: string
  status_label: string
  all_customers: boolean
  target_label: string
  customer_ids: number[]
  product_ids: number[]
  product_labels: string[]
  usage_count: number
}

export type CouponForm = {
  id: number
  code: string
  name: string
  discount_type: string
  discount_type_label: string
  discount_value: number
  discount_label: string
  starts_on: string
  ends_on: string
  period_label: string
  status_label: string
  all_customers: boolean
  target_label: string
  customer_ids: number[]
  product_ids: number[]
  product_labels: string[]
  usage_count: number
}

export type CustomerMailCandidate = {
  id: number
  code: string
  name: string
  email: string
  point_balance: number
  rank: number
  rank_label: string
  orders_count: number
  last_ordered_at: string | null
  mailable: boolean
}

export type CustomerMailDetail = {
  id: number
  subject: string
  recipients_count: number
  sent_count: number
  batch_run_id: number
  created_at: string
  body: string
  deliveries: {
    id: number
    customer_code: string
    customer_name: string
    email: string
    status: string
    status_label: string
    sent_at: string | null
    error_message: string | null
  }[]
}

export type CustomerMailSummary = {
  id: number
  subject: string
  recipients_count: number
  sent_count: number
  batch_run_id: number
  created_at: string
}

export type CustomerBase = {
  id: number
  code: string
  name: string
  address: string
  phone: string
  email: string
  point_balance: number
  orders_count: number
  rank: number
  rank_label: string
  point_rate_percent: number
  cumulative_purchase_amount: number
}

export type CustomerDetail = {
  id: number
  code: string
  name: string
  address: string
  phone: string
  email: string
  point_balance: number
  orders_count: number
  rank: number
  rank_label: string
  point_rate_percent: number
  cumulative_purchase_amount: number
  point_lots: {
    id: number
    source_label: string
    granted_points: number
    remaining_points: number
    expires_on: string
    expiring_soon: boolean
  }[]
  point_lots_total_count: number
  expiring_soon_points: number
  nearest_point_expires_on: string | null
  point_transactions: {
    id: number
    kind: string
    kind_label: string
    points: number
    signed_points: number
    balance_after: number
    order_number: string | null
    reason: string | null
    created_at: string
  }[]
  orders: {
    id: number
    order_number: string
    product_label: string
    quantity: number
    delivery_date: string
    status: string
    status_label: string
    total_amount: number | null
    used_points: number
    earned_points: number
  }[]
  orders_total_count: number
  inquiries: {
    id: number
    subject: string
    customer_name: string
    customer_contact: string
    category: string
    category_label: string
    status: string
    status_label: string
    order_id: number | null
    order_number: string | null
    related_order_number: string
    received_at: string
    updated_at: string
    startable: boolean
    completable: boolean
    returnable_to_unhandled: boolean
    reopenable: boolean
    messages: {
      id: number
      sender_type: string
      sender_label: string
      staff: boolean
      body: string
      created_at: string
    }[]
  }[]
  inquiries_total_count: number
}

export type InboundScheduleBase = {
  id: number
  schedule_number: string
  product_label: string
  quantity: number
  supplier_id: number
  supplier_label: string
  supplier_name: string
  warehouse_id: number
  warehouse_label: string
  scheduled_date: string
  status: string
  status_label: string
  editable: boolean
  overdue: boolean
  days_overdue: number | null
  receiving_label: string
}

export type InboundScheduleLines = {
  product_label: string
  quantity: number
}[]

export type InboundScheduleReceivingLines = {
  id: number
  product_label: string
  quantity: number
  shelf_id: number | null
  shelf_label: string | null
  expiry_date: string | null
  received_at: string | null
}[]

export type InboundScheduleWithLines = {
  id: number
  schedule_number: string
  product_label: string
  quantity: number
  supplier_id: number
  supplier_label: string
  supplier_name: string
  warehouse_id: number
  warehouse_label: string
  scheduled_date: string
  status: string
  status_label: string
  editable: boolean
  overdue: boolean
  days_overdue: number | null
  receiving_label: string
  lines: {
    product_label: string
    quantity: number
  }[]
}

export type InquiryBase = {
  id: number
  subject: string
  customer_name: string
  customer_contact: string
  category: string
  category_label: string
  status: string
  status_label: string
  order_id: number | null
  order_number: string | null
  related_order_number: string
  received_at: string
  updated_at: string
  startable: boolean
  completable: boolean
  returnable_to_unhandled: boolean
  reopenable: boolean
}

export type InquiryMessages = {
  id: number
  sender_type: string
  sender_label: string
  staff: boolean
  body: string
  created_at: string
}[]

export type InquiryWithMessages = {
  id: number
  subject: string
  customer_name: string
  customer_contact: string
  category: string
  category_label: string
  status: string
  status_label: string
  order_id: number | null
  order_number: string | null
  related_order_number: string
  received_at: string
  updated_at: string
  startable: boolean
  completable: boolean
  returnable_to_unhandled: boolean
  reopenable: boolean
  messages: {
    id: number
    sender_type: string
    sender_label: string
    staff: boolean
    body: string
    created_at: string
  }[]
}

export type LineSummaryLines = {
  product_label: string
  quantity: number
}[]

export type OrderBase = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  customer_id: number
  customer_code: string
  customer_name: string
  customer_label: string
  used_points: number
  earned_points: number
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_date: string
  carrier: string
  carrier_label: string
  status: string
  status_label: string
  awaiting_allocation: boolean
  packable: boolean
  boxed: boolean
  overdue: boolean
  days_overdue: number | null
  warehouse_id: number | null
  warehouse_label: string | null
  subtotal: number | null
  tax_breakdown: { tax_rate: number; taxable_amount: number; tax_amount: number }[]
  tax_total: number | null
  discount_total: number
  total_amount: number | null
}

export type OrderLines = {
  product_label: string
  quantity: number
  unit_price: number | null
  tax_rate: number
  amount: number | null
  coupon_code: string | null
  coupon_discount_amount: number | null
}[]

export type OrderWithLines = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  customer_id: number
  customer_code: string
  customer_name: string
  customer_label: string
  used_points: number
  earned_points: number
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_date: string
  carrier: string
  carrier_label: string
  status: string
  status_label: string
  awaiting_allocation: boolean
  packable: boolean
  boxed: boolean
  overdue: boolean
  days_overdue: number | null
  warehouse_id: number | null
  warehouse_label: string | null
  subtotal: number | null
  tax_breakdown: { tax_rate: number; taxable_amount: number; tax_amount: number }[]
  tax_total: number | null
  discount_total: number
  total_amount: number | null
  lines: {
    product_label: string
    quantity: number
    unit_price: number | null
    tax_rate: number
    amount: number | null
    coupon_code: string | null
    coupon_discount_amount: number | null
  }[]
}

export type PackingRunPicking = {
  id: number
  boxes_count: number
  orders_count: number
  total_quantity: number
  packed_at: string
}

export type PackingRunSummary = {
  id: number
  boxes_count: number
  orders_count: number
  packed_at: string
  exported: boolean
  exportable: boolean
  exported_at: string | null
}

export type ProductBase = {
  id: number
  code: string
  name: string
  category: string | null
  weight_grams: number
  packing_type: string
  packing_label: string
  mail_delivery: boolean
  cool_delivery: boolean
  fragile: boolean
  hazardous: boolean
  handling_labels: string[]
  default_supplier_id: number | null
  default_supplier_label: string | null
  volume_rate: number | null
  low_stock_threshold: number | null
  price: number | null
  tax_rate: number
  coupon: boolean
  units_per_box: number | null
}

export type ProductForm = {
  id: number
  code: string
  name: string
  category: string | null
  weight_grams: number
  packing_type: string
  packing_label: string
  mail_delivery: boolean
  cool_delivery: boolean
  fragile: boolean
  hazardous: boolean
  handling_labels: string[]
  default_supplier_id: number | string
  default_supplier_label: string | null
  volume_rate: number | string
  low_stock_threshold: number | string
  price: number | string
  tax_rate: number
  coupon: boolean
  units_per_box: number | null
}

export type PurchaseOrderBase = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  supplier_id: number
  supplier_label: string
  supplier_name: string
  warehouse_id: number
  warehouse_label: string
  order_date: string
  desired_delivery_date: string
  status: string
  status_label: string
  subtotal: number
  tax_total: number
  total_amount: number
  tax_breakdown: { tax_rate: number; taxable_amount: number; tax_amount: number }[]
  editable: boolean
  deletable: boolean
  placeable: boolean
  completable: boolean
  cancellable: boolean
}

export type PurchaseOrderDetailLines = {
  id: number
  product_id: number
  product_label: string
  quantity: number
  unit_price: number
  tax_rate: number
  amount: number
}[]

export type PurchaseOrderLines = {
  product_label: string
  quantity: number
}[]

export type PurchaseOrderWithDetailLines = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  supplier_id: number
  supplier_label: string
  supplier_name: string
  warehouse_id: number
  warehouse_label: string
  order_date: string
  desired_delivery_date: string
  status: string
  status_label: string
  subtotal: number
  tax_total: number
  total_amount: number
  tax_breakdown: { tax_rate: number; taxable_amount: number; tax_amount: number }[]
  editable: boolean
  deletable: boolean
  placeable: boolean
  completable: boolean
  cancellable: boolean
  lines: {
    id: number
    product_id: number
    product_label: string
    quantity: number
    unit_price: number
    tax_rate: number
    amount: number
  }[]
}

export type PurchaseOrderWithLines = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  supplier_id: number
  supplier_label: string
  supplier_name: string
  warehouse_id: number
  warehouse_label: string
  order_date: string
  desired_delivery_date: string
  status: string
  status_label: string
  subtotal: number
  tax_total: number
  total_amount: number
  tax_breakdown: { tax_rate: number; taxable_amount: number; tax_amount: number }[]
  editable: boolean
  deletable: boolean
  placeable: boolean
  completable: boolean
  cancellable: boolean
  lines: {
    product_label: string
    quantity: number
  }[]
}

export type ShipmentBoxDetail = {
  id: number
  order_id: number
  order_numbers_label: string
  slip_number: string
  delivery_type_label: string
  handling_labels: string[]
  order_number: string
  recipient_name: string
  delivery_date: string
  carrier_label: string
  total_quantity: number
  inspected_count: number
  total_count: number
  ready: boolean
  returned: boolean
  tracking_url: string | null
  lines: {
    location_label: string
    shelf_label: string
    quantity: number
    product_label: string
    stock_before: number
    stock_after: number
    inspected: boolean
  }[]
}

export type ShipmentBoxInspection = {
  box_id: number
  order_id: number
  order_numbers_label: string
  order_number: string
  slip_number: string
  delivery_type_label: string
  lines: {
    location_label: string
    shelf_label: string
    quantity: number
    allocation_id: number
    product_code: string
    product_name: string
    inspected: boolean
  }[]
  completed: boolean
}

export type ShipmentBoxPackingRow = {
  id: number
  slip_number: string
  delivery_type_label: string
  status_label: string
  shipped: boolean
  returned: boolean
  items_count: number
  total_quantity: number
  order_numbers: string[]
  consolidated: boolean
}

export type ShipmentBoxReturnBox = {
  id: number
  slip_number: string
  order_number: string
  order_numbers_label: string
  delivery_type_label: string
  recipient_name: string
  total_quantity: number
  lines: {
    location_label: string
    shelf_label: string
    quantity: number
    product_label: string
  }[]
}

export type ShipmentBoxSlip = {
  box_id: number
  order_id: number
  order_numbers_label: string
  slip_number: string
  delivery_type_label: string
  handling_labels: string[]
  order_number: string
  carrier_label: string
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_date: string
  lines: {
    location_label: string
    shelf_label: string
    quantity: number
    product_code: string
    product_name: string
    handling_labels: string[]
    qr_svg: string
  }[]
}

export type ShipmentBoxSummary = {
  id: number
  order_id: number
  order_numbers_label: string
  slip_number: string
  delivery_type_label: string
  handling_labels: string[]
  order_number: string
  recipient_name: string
  delivery_date: string
  carrier_label: string
  total_quantity: number
  inspected_count: number
  total_count: number
  ready: boolean
  returned: boolean
  tracking_url: string | null
}

export type ShipmentReturnBase = {
  id: number
  slip_number: string
  order_number: string
  order_numbers_label: string
  delivery_type_label: string
  total_quantity: number
  reason_label: string
  returned_at: string
  restocked_at: string | null
  restockable: boolean
  cancellable: boolean
}

export type ShortageSimulationResult = {
  id: number
  order_number: string
  delivery_date: string
  status: string
  status_label: string
  available_date: string | null
  in_time: boolean | null
  shortages: {
    product_code: string
    product_name: string
    required_quantity: number
    shortage_quantity: number
  }[]
}

export type ShortageSimulationRun = {
  id: number
  trigger_label: string
  executed_at: string
  orders_count: number
  allocatable_count: number
  inbound_covered_count: number
  shortage_count: number
}

export type Stock = {
  id: number
  location_label: string
  shelf_code: string
  shelf_name: string
  lot_number: string
  expiry_date: string | null
  quantity: number
  allocated_quantity: number
  available_quantity: number
  expired_quantity: number
}

export type WebhookAttempt = {
  attempt_number: number
  response_code: number | null
  error_message: string | null
  succeeded: boolean
  attempted_at: string
}

export type WebhookDelivery = {
  id: number
  event: string
  event_label: string
  subject_label: string | null
  status: string
  status_label: string
  resendable: boolean
  attempts_count: number
  last_response_code: number | null
  last_error: string | null
  last_attempted_at: string | null
  created_at: string
  attempts: {
    attempt_number: number
    response_code: number | null
    error_message: string | null
    succeeded: boolean
    attempted_at: string
  }[]
}

export type WebhookDetail = {
  id: number
  name: string
  url: string
  enabled: boolean
  events: string[]
  secret: string
  events_with_labels: {
    name: string
    label: string
  }[]
}

export type WebhookForm = {
  id: number
  name: string
  url: string
  enabled: boolean
  events: string[]
  secret: string
}

export type WebhookSummary = {
  id: number
  name: string
  url: string
  enabled: boolean
  events_count: number
}
