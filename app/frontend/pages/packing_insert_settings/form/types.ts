import type { LabeledOption, ValueOption } from '../../../types'

export type PackingInsertSettingItemForm = {
  id?: number
  product_registry_id: number | string
  quantity: number | string
  _destroy?: boolean
}

export type PackingInsertSettingFormData = {
  id?: number
  target_type: string
  product_id: number | string
  product_plan_id: number | string
  customer_id: number | string
  starts_on: string
  ends_on: string
  items_attributes: PackingInsertSettingItemForm[]
}

export type PackingInsertSettingFormOptions = {
  target_types: ValueOption[]
  products: LabeledOption[]
  product_plans: LabeledOption[]
  customers: LabeledOption[]
  insert_items: LabeledOption[]
}
