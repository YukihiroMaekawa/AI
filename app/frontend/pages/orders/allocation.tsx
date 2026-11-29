import { Head, Link, router } from '@inertiajs/react'

type OrderInfo = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  recipient_name: string
  delivery_date: string
  status: string
  status_label: string
}

type Row = {
  location_label: string
  shelf_label: string
  stock_quantity: number
  allocated_quantity: number
  available_quantity: number
  take: number
}

export default function OrderAllocation({
  order,
  mode,
  rows,
  required,
  total_available,
  sufficient,
}: {
  order: OrderInfo
  mode: 'preview' | 'allocated'
  rows: Row[]
  required?: number
  total_available?: number
  sufficient?: boolean
}) {
  const allocate = () => {
    if (window.confirm('この内訳で引当を確定しますか？')) {
      router.post(`/orders/${order.id}/allocation`)
    }
  }

  const release = () => {
    if (window.confirm('引当を取り消しますか？在庫は元の状態に戻ります。')) {
      router.delete(`/orders/${order.id}/allocation`)
    }
  }

  return (
    <div>
      <Head title="在庫引当" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">在庫引当</h1>

      <div className="mb-6 rounded border border-slate-200 p-4">
        <p className="mb-1">
          注文番号: <span className="font-semibold">{order.order_number}</span>（{order.status_label}）
        </p>
        <p className="mb-1">
          商品: {order.product_label} / 個数: {order.quantity}
        </p>
        <p>
          出荷先: {order.recipient_name} / 配送予定日: {order.delivery_date}
        </p>
      </div>

      {mode === 'preview' && !sufficient && (
        <div className="mb-6 rounded border border-red-300 bg-red-50 p-4 text-red-700">
          在庫が不足しています。必要数 {required} に対して、引当可能数は {total_available} です。
        </div>
      )}

      <table className="mb-6 w-full border-collapse text-left">
        <thead>
          <tr className="border-b border-slate-300 text-sm text-slate-600">
            <th className="py-2 pr-4">ロケーション</th>
            <th className="py-2 pr-4">棚</th>
            <th className="py-2 pr-4">在庫数</th>
            <th className="py-2 pr-4">引当済み数</th>
            <th className="py-2 pr-4">引当可能数</th>
            <th className="py-2">{mode === 'allocated' ? '引当数' : '今回の引当数'}</th>
          </tr>
        </thead>
        <tbody>
          {rows.map((row, i) => (
            <tr key={i} className="border-b border-slate-200">
              <td className="py-2 pr-4">{row.location_label}</td>
              <td className="py-2 pr-4">{row.shelf_label}</td>
              <td className="py-2 pr-4">{row.stock_quantity}</td>
              <td className="py-2 pr-4">{row.allocated_quantity}</td>
              <td className="py-2 pr-4">{row.available_quantity}</td>
              <td className="py-2 font-semibold">{row.take}</td>
            </tr>
          ))}
        </tbody>
      </table>

      <div className="flex items-center gap-3">
        {mode === 'preview' ? (
          <button
            onClick={allocate}
            disabled={!sufficient}
            className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40 disabled:opacity-40"
          >
            引当を確定する
          </button>
        ) : (
          <button onClick={release} className="rounded-lg bg-rose-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-rose-500 disabled:opacity-40">
            引当を取り消す
          </button>
        )}
        <Link href="/orders" className="text-sm text-sm font-medium text-slate-500 hover:text-slate-700">
          注文一覧に戻る
        </Link>
      </div>
    </div>
  )
}
