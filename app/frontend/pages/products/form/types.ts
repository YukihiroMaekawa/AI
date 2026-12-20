export type ProductRegistryForm = {
  id?: number
  category: string
  weight_grams: number | string
  packing_type: string
  packaging_size: number | string
  artist_ticket: boolean
  mail_delivery: boolean
  cool_delivery: boolean
  fragile: boolean
  hazardous: boolean
  volume_rate: number | string
  low_stock_threshold: number | string
  default_supplier_id: number | string
  coupon: boolean
  subscription_delivery: boolean
  insert_item: boolean
}

export type ProductVariantForm = {
  id?: number
  sales_code: string
  sku: string
  color: string | null
  size: string | null
  ticket_type: string
  price: number | string
  tax_rate: number
  image_url: string | null
  image: File | null
  remove_image: boolean
  units_per_box?: number | null
  _destroy?: boolean
  product_registry_attributes: ProductRegistryForm
}

export type ProductFormData = {
  id?: number
  code: string
  name: string
  product_plan_id: number | string
  venue_id: number | string
  product_variants_attributes: ProductVariantForm[]
}

export type ProductPlanOption = {
  id: number
  label: string
  sales_type: string
  ticket_issuance_method: string | null
}

export type FormErrors = Record<string, string | string[] | undefined>
