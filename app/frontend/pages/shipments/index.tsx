import { Head, Link } from '@inertiajs/react'

type Summary = {
  id: number
  order_number: string
  slip_number: string | null
  product_label: string
  quantity: number
  recipient_name: string
  delivery_date: string | null
  carrier_label: string
  inspected_count: number
  total_count: number
  ready: boolean
}

export default function ShipmentsIndex({
  waiting,
  shipped,
}: {
  waiting: Summary[]
  shipped: Summary[]
}) {
  return (
    <div className="mx-auto max-w-6xl p-6">
      <Head title="出庫登録" />
      <h1 className="mb-6 text-2xl font-bold">出庫登録</h1>

      <h2 className="mb-3 text-lg font-semibold">出庫待ち（引当済み）</h2>
      {waiting.length === 0 ? (
        <p className="mb-10 text-slate-500">出庫待ちの注文はありません。</p>
      ) : (
        <table className="mb-10 w-full border-collapse text-sm">
          <thead>
            <tr className="border-b border-slate-300 text-left">
              <th className="py-2 pr-4">注文番号</th>
              <th className="py-2 pr-4">伝票番号</th>
              <th className="py-2 pr-4">商品</th>
              <th className="py-2 pr-4">個数</th>
              <th className="py-2 pr-4">出荷先</th>
              <th className="py-2 pr-4">配送予定日</th>
              <th className="py-2 pr-4">検品</th>
              <th className="py-2"></th>
            </tr>
          </thead>
          <tbody>
            {waiting.map((o) => (
              <tr key={o.id} className="border-b border-slate-200">
                <td className="py-2 pr-4">{o.order_number}</td>
                <td className="py-2 pr-4">{o.slip_number}</td>
                <td className="py-2 pr-4">{o.product_label}</td>
                <td className="py-2 pr-4">{o.quantity}</td>
                <td className="py-2 pr-4">{o.recipient_name}</td>
                <td className="py-2 pr-4">{o.delivery_date}</td>
                <td className="py-2 pr-4">
                  {o.inspected_count} / {o.total_count} 件
                  {o.ready && <span className="ml-2 font-semibold text-green-700">検品完了</span>}
                </td>
                <td className="py-2">
                  <Link href={`/orders/${o.id}/shipment`} className="underline">
                    出庫登録
                  </Link>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}

      <h2 className="mb-3 text-lg font-semibold">出荷済み（最近20件）</h2>
      {shipped.length === 0 ? (
        <p className="text-slate-500">出荷済みの注文はまだありません。</p>
      ) : (
        <table className="w-full border-collapse text-sm">
          <thead>
            <tr className="border-b border-slate-300 text-left">
              <th className="py-2 pr-4">注文番号</th>
              <th className="py-2 pr-4">伝票番号</th>
              <th className="py-2 pr-4">商品</th>
              <th className="py-2 pr-4">個数</th>
              <th className="py-2 pr-4">出荷先</th>
              <th className="py-2 pr-4">業者</th>
            </tr>
          </thead>
          <tbody>
            {shipped.map((o) => (
              <tr key={o.id} className="border-b border-slate-200">
                <td className="py-2 pr-4">{o.order_number}</td>
                <td className="py-2 pr-4">{o.slip_number}</td>
                <td className="py-2 pr-4">{o.product_label}</td>
                <td className="py-2 pr-4">{o.quantity}</td>
                <td className="py-2 pr-4">{o.recipient_name}</td>
                <td className="py-2 pr-4">{o.carrier_label}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </div>
  )
}
