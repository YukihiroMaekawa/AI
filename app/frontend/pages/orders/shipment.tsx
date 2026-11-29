import { Head, Link, router, usePage } from '@inertiajs/react'

type Line = {
  product_label: string
  location_label: string
  shelf_label: string
  quantity: number
  stock_before: number
  stock_after: number
  inspected: boolean
}

type Shipment = {
  id: number
  order_number: string
  slip_number: string | null
  product_label: string
  quantity: number
  recipient_name: string
  delivery_date: string | null
  inspected_count: number
  total_count: number
  ready: boolean
  lines: Line[]
}

export default function OrderShipment({ shipment }: { shipment: Shipment }) {
  const { errors } = usePage().props as unknown as { errors: Record<string, string> }

  const ship = () => {
    if (window.confirm('出庫を確定しますか？在庫が減り、注文は出荷済になります。')) {
      router.post(`/orders/${shipment.id}/ship`)
    }
  }

  return (
    <div>
      <Head title="出庫登録" />
      <h1 className="mb-2 text-2xl font-bold tracking-tight text-slate-900">出庫登録</h1>
      <p className="mb-6 text-slate-600">
        注文番号: {shipment.order_number} / 伝票番号: {shipment.slip_number} / 出荷先:{' '}
        {shipment.recipient_name} / 配送予定日: {shipment.delivery_date}
      </p>

      {errors.base && (
        <div className="mb-6 rounded border border-red-300 bg-red-50 p-4 text-red-700">
          {errors.base}
        </div>
      )}

      {!shipment.ready && (
        <div className="mb-6 rounded border border-amber-300 bg-amber-50 p-4 text-amber-800">
          検品が完了していません（{shipment.inspected_count} / {shipment.total_count} 件）。
          先に
          <Link href={`/orders/${shipment.id}/inspection`} className="mx-1 underline">
            検品
          </Link>
          を完了してください。
        </div>
      )}

      <table className="mb-6 w-full border-collapse text-sm">
        <thead>
          <tr className="border-b border-slate-300 text-left">
            <th className="py-2 pr-4">商品</th>
            <th className="py-2 pr-4">ロケーション</th>
            <th className="py-2 pr-4">棚</th>
            <th className="py-2 pr-4">出庫数</th>
            <th className="py-2 pr-4">在庫（出庫前 → 出庫後）</th>
            <th className="py-2">検品</th>
          </tr>
        </thead>
        <tbody>
          {shipment.lines.map((line, i) => (
            <tr key={i} className="border-b border-slate-200">
              <td className="py-2 pr-4">{line.product_label}</td>
              <td className="py-2 pr-4">{line.location_label}</td>
              <td className="py-2 pr-4">{line.shelf_label}</td>
              <td className="py-2 pr-4">{line.quantity}</td>
              <td className="py-2 pr-4">
                {line.stock_before} → {line.stock_after}
              </td>
              <td className="py-2">{line.inspected ? '検品済み' : '未検品'}</td>
            </tr>
          ))}
        </tbody>
      </table>

      <div className="flex items-center gap-3">
        <button
          onClick={ship}
          disabled={!shipment.ready}
          className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40 disabled:opacity-40"
        >
          出庫を確定する
        </button>
        <Link href="/shipments" className="text-sm text-sm font-medium text-slate-500 hover:text-slate-700">
          出庫登録一覧に戻る
        </Link>
      </div>
    </div>
  )
}
