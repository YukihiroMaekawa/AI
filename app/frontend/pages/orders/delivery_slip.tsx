import { Head, Link } from '@inertiajs/react'

type Line = {
  product_code: string
  product_name: string
  location_label: string
  shelf_label: string
  quantity: number
  qr_svg: string
}

type Slip = {
  order_id: number
  order_number: string
  slip_number: string
  carrier_label: string
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_date: string
  lines: Line[]
}

export default function DeliverySlip({ slip }: { slip: Slip }) {
  return (
    <div>
      <Head title="配送伝票" />
      <div className="mb-6 flex items-center justify-between">
        <h1 className="text-2xl font-bold tracking-tight text-slate-900">配送伝票</h1>
        <div className="flex gap-2">
          <Link
            href={`/orders/${slip.order_id}/inspection`}
            className="rounded-lg bg-slate-800 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-slate-700 disabled:opacity-40"
          >
            検品する
          </Link>
          <a
            href={`/orders/${slip.order_id}/delivery_slip/pdf`}
            className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40"
          >
            PDFをダウンロード
          </a>
        </div>
      </div>

      <div className="mb-6 rounded border border-slate-200 p-4">
        <p className="mb-1">
          伝票番号: <span className="font-semibold">{slip.slip_number}</span>
        </p>
        <p className="mb-1">注文番号: {slip.order_number}</p>
        <p className="mb-1">配送業者: {slip.carrier_label}</p>
        <p>配送予定日: {slip.delivery_date}</p>
      </div>

      <div className="mb-6 rounded border border-slate-200 p-4">
        <h2 className="mb-2 font-semibold">お届け先</h2>
        <p>{slip.recipient_name}</p>
        <p>{slip.recipient_address}</p>
        {slip.recipient_phone && <p>電話: {slip.recipient_phone}</p>}
      </div>

      <h2 className="mb-3 font-semibold">引当明細</h2>
      <div className="space-y-3">
        {slip.lines.map((line, i) => (
          <div
            key={i}
            className="flex items-center justify-between rounded border border-slate-200 p-4"
          >
            <div>
              <p className="font-semibold">
                {line.product_code} {line.product_name}
              </p>
              <p className="text-sm text-slate-600">
                {line.location_label} / {line.shelf_label}
              </p>
              <p className="text-sm">数量: {line.quantity}</p>
            </div>
            <div
              className="h-24 w-24 [&>svg]:h-full [&>svg]:w-full"
              dangerouslySetInnerHTML={{ __html: line.qr_svg }}
            />
          </div>
        ))}
      </div>

      <p className="mt-6 text-sm">
        <Link href="/orders" className="text-sm font-medium text-slate-500 hover:text-slate-700">
          注文一覧に戻る
        </Link>
      </p>
    </div>
  )
}
