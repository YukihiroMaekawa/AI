import { Link, useForm } from '@inertiajs/react'

export type OrderFormData = {
  order_number: string
  product_id: number | string
  quantity: number
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_date: string
  status: string
  carrier: string
}

export type Option = { id?: number; value?: string; label: string }

function Err({ messages }: { messages?: string | string[] }) {
  if (!messages) return null
  const list = Array.isArray(messages) ? messages : [messages]
  return <p className="mt-1 text-sm text-red-600">{list.join('、')}</p>
}

export default function OrderForm({
  initial,
  products,
  statuses,
  carriers,
  url,
  method,
  submitLabel,
  numberReadOnly,
}: {
  initial: OrderFormData
  products: { id: number; label: string }[]
  statuses: { value: string; label: string }[]
  carriers: { value: string; label: string }[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  numberReadOnly?: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<OrderFormData>(initial)
  const submit = (e: React.FormEvent) => {
    e.preventDefault()
    if (method === 'post') post(url)
    else patch(url)
  }
  const inputClass = 'w-full rounded-lg border-slate-300 px-3 py-2 shadow-sm focus:border-brand-500 focus:ring-brand-500 focus:outline-none'

  return (
    <form onSubmit={submit} className="mx-auto max-w-xl space-y-4 p-6">
      <div>
        <label className="mb-1 block text-sm font-medium">注文番号</label>
        <input
          className={inputClass}
          value={data.order_number}
          readOnly={numberReadOnly}
          onChange={(e) => setData('order_number', e.target.value)}
        />
        <Err messages={errors.order_number} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">商品</label>
        <select
          className={inputClass}
          value={data.product_id}
          onChange={(e) => setData('product_id', e.target.value)}
        >
          <option value="">選択してください</option>
          {products.map((p) => (
            <option key={p.id} value={p.id}>
              {p.label}
            </option>
          ))}
        </select>
        <Err messages={errors.product_id} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">個数</label>
        <input
          className={inputClass}
          type="number"
          min={1}
          step={1}
          value={data.quantity}
          onChange={(e) => setData('quantity', Number(e.target.value))}
        />
        <Err messages={errors.quantity} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">出荷先名</label>
        <input
          className={inputClass}
          value={data.recipient_name}
          onChange={(e) => setData('recipient_name', e.target.value)}
        />
        <Err messages={errors.recipient_name} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">出荷先住所</label>
        <textarea
          className={inputClass}
          rows={2}
          value={data.recipient_address}
          onChange={(e) => setData('recipient_address', e.target.value)}
        />
        <Err messages={errors.recipient_address} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">電話番号（任意）</label>
        <input
          className={inputClass}
          value={data.recipient_phone}
          onChange={(e) => setData('recipient_phone', e.target.value)}
        />
        <Err messages={errors.recipient_phone} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">配送予定日</label>
        <input
          className={inputClass}
          type="date"
          value={data.delivery_date}
          onChange={(e) => setData('delivery_date', e.target.value)}
        />
        <Err messages={errors.delivery_date} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">ステータス</label>
        <select
          className={inputClass}
          value={data.status}
          onChange={(e) => setData('status', e.target.value)}
        >
          {statuses.map((s) => (
            <option key={s.value} value={s.value}>
              {s.label}
            </option>
          ))}
        </select>
        <Err messages={errors.status} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">配送業者</label>
        <select
          className={inputClass}
          value={data.carrier}
          onChange={(e) => setData('carrier', e.target.value)}
        >
          {carriers.map((c) => (
            <option key={c.value} value={c.value}>
              {c.label}
            </option>
          ))}
        </select>
        <Err messages={errors.carrier} />
      </div>
      <div className="flex items-center gap-3 pt-2">
        <button
          type="submit"
          disabled={processing}
          className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40 disabled:opacity-50"
        >
          {submitLabel}
        </button>
        <Link href="/orders" className="text-sm text-sm font-medium text-slate-500 hover:text-slate-700">
          一覧に戻る
        </Link>
      </div>
    </form>
  )
}
