import { Link, useForm } from '@inertiajs/react'

export type ProductFormData = {
  code: string
  name: string
  category: string
  weight_grams: number | string
  packing_type: string
}

export type PackingTypeOption = { value: string; label: string }

function FieldError({ messages }: { messages?: string | string[] }) {
  if (!messages) return null
  const list = Array.isArray(messages) ? messages : [messages]
  return <p className="mt-1 text-sm text-red-600">{list.join('、')}</p>
}

export default function ProductForm({
  initial,
  packingTypes,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: ProductFormData
  packingTypes: PackingTypeOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<ProductFormData>(initial)

  const submit = (e: React.FormEvent) => {
    e.preventDefault()
    if (method === 'post') post(url)
    else patch(url)
  }

  const inputClass =
    'w-full rounded-lg border-slate-300 px-3 py-2 shadow-sm focus:border-brand-500 focus:ring-brand-500 focus:border-slate-500 focus:outline-none'

  return (
    <form onSubmit={submit} className="mx-auto max-w-xl space-y-4 p-6">
      <div>
        <label className="mb-1 block text-sm font-medium">商品コード</label>
        <input
          className={inputClass}
          value={data.code}
          readOnly={codeReadOnly}
          onChange={(e) => setData('code', e.target.value)}
        />
        <FieldError messages={errors.code} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">商品名</label>
        <input
          className={inputClass}
          value={data.name}
          onChange={(e) => setData('name', e.target.value)}
        />
        <FieldError messages={errors.name} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">カテゴリ</label>
        <input
          className={inputClass}
          value={data.category}
          onChange={(e) => setData('category', e.target.value)}
        />
        <FieldError messages={errors.category} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">重量（g）</label>
        <input
          className={inputClass}
          type="number"
          min={1}
          step={1}
          value={data.weight_grams}
          onChange={(e) => setData('weight_grams', e.target.value)}
        />
        <FieldError messages={errors.weight_grams} />
      </div>
      <div>
        <label className="mb-1 block text-sm font-medium">梱包区分</label>
        <select
          className={inputClass}
          value={data.packing_type}
          onChange={(e) => setData('packing_type', e.target.value)}
        >
          {packingTypes.map((option) => (
            <option key={option.value} value={option.value}>
              {option.label}
            </option>
          ))}
        </select>
        <FieldError messages={errors.packing_type} />
      </div>
      <div className="flex items-center gap-3 pt-2">
        <button
          type="submit"
          disabled={processing}
          className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40 disabled:opacity-50"
        >
          {submitLabel}
        </button>
        <Link href="/products" className="text-sm text-sm font-medium text-slate-500 hover:text-slate-700">
          一覧に戻る
        </Link>
      </div>
    </form>
  )
}
