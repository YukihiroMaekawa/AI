import type { HandlingBadge } from '../../../types'

export type ProductVariant = {
  id: number
  sales_code: string
  sku: string
  color: string | null
  size: string | null
  ticket_type: string | null
  ticket_product: boolean
  artist_ticket: boolean
  price: number | null
  tax_rate: number
  category: string | null
  weight_grams: number | null
  packing_label: string | null
  packaging_size: number | null
  mail_delivery: boolean
  cool_delivery: boolean
  handling_badges: HandlingBadge[]
  volume_rate: number | null
  units_per_box: number | null
  coupon: boolean
  subscription_delivery: boolean
  default_supplier_label: string | null
  image_url: string | null
}

export type Product = {
  id: number
  code: string
  name: string
  product_plan_label: string | null
  venue_label: string | null
  orderable: boolean
  variants: ProductVariant[]
}

export type ProductFilters = {
  code: string
  name: string
  category: string
  fragile: string
  hazardous: string
  coupon: string
}
