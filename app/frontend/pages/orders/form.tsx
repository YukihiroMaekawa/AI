import { useMasterForm } from '../../lib/useMasterForm'
import { useEffect, useRef, useState } from 'react'
import OrderFormView from './formView'
import type { OrderAmounts, OrderFormData, OrderPointPreview } from './form/types'
import { useLineItems } from '../../lib/useLineItems'
import type { LabeledOption, ValueOption } from '../../types'

export type { OrderAmounts, OrderFormData, OrderLineForm, OrderPointPreview } from './form/types'

const POINT_PREVIEW_ERROR =
  'ポイント残高の取得に失敗しました。ネットワークやログイン状態を確認して、もう一度お試しください'

// ポイント表示プレビューの取得。!res.ok はセッション切れやサーバーエラー
// 等の本当の通信失敗だけを指すため、例外にしてメッセージ表示する
async function fetchPointPreview(body: Record<string, unknown>): Promise<OrderPointPreview> {
  const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
  const res = await fetch('/orders/point_preview', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': token || '' },
    body: JSON.stringify(body),
  })
  if (!res.ok) throw new Error(`HTTP ${res.status}`)
  return res.json()
}

// コンテナコンポーネント: useMasterForm による状態と送信、ポイント表示
// プレビューの取得を担当し、描画は View に委ねる
export default function OrderForm({
  initial,
  productVariants,
  customers,
  carriers,
  paymentMethods,
  deliveryTimeSlots,
  url,
  method,
  submitLabel,
  numberReadOnly,
  amounts,
  customerReadOnly,
  readOnly,
  orderId,
  initialPointPreview,
}: {
  initial: OrderFormData
  productVariants: LabeledOption[]
  customers: LabeledOption[]
  carriers: ValueOption[]
  paymentMethods: ValueOption[]
  deliveryTimeSlots: ValueOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  numberReadOnly?: boolean
  amounts?: OrderAmounts
  customerReadOnly?: boolean
  readOnly?: boolean
  orderId?: number
  initialPointPreview?: OrderPointPreview | null
}) {
  const { data, setData, errors, processing, submit, onFieldChange } = useMasterForm(
    initial,
    url,
    method,
  )
  const [pointPreview, setPointPreview] = useState<OrderPointPreview | null>(
    initialPointPreview ?? null,
  )
  const [pointPreviewError, setPointPreviewError] = useState<string | null>(null)
  // 取得の競合で古い結果が新しい入力を上書きしないよう、連番で捨てる
  const previewSeqRef = useRef(0)
  // 編集画面の初期表示はサーバー側で計算済みのため、同じ入力では取り直さない
  const initialPreviewKeyRef = useRef(
    initialPointPreview
      ? JSON.stringify({
          customer_id: initial.customer_id,
          used_points: initial.used_points,
          lines: initial.lines,
        })
      : null,
  )

  const { customer_id: customerId, used_points: usedPoints, lines } = data
  useEffect(() => {
    if (readOnly) return
    if (!customerId) {
      setPointPreview(null)
      setPointPreviewError(null)
      return
    }
    const key = JSON.stringify({ customer_id: customerId, used_points: usedPoints, lines })
    if (key === initialPreviewKeyRef.current) return
    initialPreviewKeyRef.current = null

    const seq = ++previewSeqRef.current
    const timer = setTimeout(() => {
      fetchPointPreview({
        customer_id: customerId,
        order_id: orderId,
        used_points: usedPoints,
        lines,
      })
        .then((preview) => {
          if (previewSeqRef.current !== seq) return
          setPointPreview(preview)
          setPointPreviewError(null)
        })
        .catch(() => {
          if (previewSeqRef.current !== seq) return
          setPointPreview(null)
          setPointPreviewError(POINT_PREVIEW_ERROR)
        })
    }, 400)
    return () => clearTimeout(timer)
  }, [customerId, usedPoints, lines, orderId, readOnly])

  const { onLineChange, onAddLine, onRemoveLine } = useLineItems(
    data.lines,
    (lines) => setData('lines', lines),
    () => ({ product_variant_id: '', quantity: 1 }),
  )

  return (
    <OrderFormView
      data={data}
      errors={errors}
      processing={processing}
      productVariants={productVariants}
      customers={customers}
      carriers={carriers}
      paymentMethods={paymentMethods}
      deliveryTimeSlots={deliveryTimeSlots}
      submitLabel={submitLabel}
      numberReadOnly={numberReadOnly}
      amounts={amounts}
      customerReadOnly={customerReadOnly}
      readOnly={readOnly}
      pointPreview={pointPreview}
      pointPreviewError={pointPreviewError}
      onUseAllPoints={() => {
        if (pointPreview?.usable_limit !== null && pointPreview?.usable_limit !== undefined) {
          setData('used_points', pointPreview.usable_limit)
        }
      }}
      onFieldChange={onFieldChange}
      onLineChange={onLineChange}
      onAddLine={onAddLine}
      onRemoveLine={onRemoveLine}
      onSubmit={submit}
    />
  )
}
