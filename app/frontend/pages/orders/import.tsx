import { Head, Link, useForm } from '@inertiajs/react'

type ImportResult = {
  imported: number
  skipped: number
  errors: { line: number; reason: string }[]
} | null

export default function OrderImport({ result }: { result: ImportResult }) {
  const { setData, post, processing, errors } = useForm<{ file: File | null }>({ file: null })

  const submit = (e: React.FormEvent) => {
    e.preventDefault()
    post('/orders/import')
  }

  return (
    <div>
      <Head title="注文CSV取り込み" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">注文CSV取り込み</h1>

      <p className="mb-4 text-sm text-slate-600">
        CSVの列: order_number, product_code, quantity, recipient_name, recipient_address,
        recipient_phone, delivery_date, status（statusが空の場合は未出荷になります）
      </p>
      <p className="mb-6 text-sm">
        <a href="/orders/template" className="underline">
          テンプレートCSVをダウンロード
        </a>
      </p>

      <form onSubmit={submit} className="mb-8 flex items-center gap-3">
        <input
          type="file"
          accept=".csv,text/csv"
          onChange={(e) => setData('file', e.target.files?.[0] ?? null)}
        />
        <button
          type="submit"
          disabled={processing}
          className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40 disabled:opacity-50"
        >
          取り込む
        </button>
      </form>
      {errors.file && <p className="mb-4 text-sm text-red-600">{errors.file}</p>}

      {result && (
        <div className="rounded border border-slate-200 p-4">
          <h2 className="mb-2 font-semibold">取り込み結果</h2>
          <p className="mb-2 text-sm">
            取り込み {result.imported} 件 / スキップ {result.skipped} 件
          </p>
          {result.errors.length > 0 && (
            <table className="w-full border-collapse text-left text-sm">
              <thead>
                <tr className="border-b border-slate-300 text-slate-600">
                  <th className="py-1 pr-4">行</th>
                  <th className="py-1">理由</th>
                </tr>
              </thead>
              <tbody>
                {result.errors.map((error, i) => (
                  <tr key={i} className="border-b border-slate-200">
                    <td className="py-1 pr-4">{error.line}</td>
                    <td className="py-1">{error.reason}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      )}

      <p className="mt-6 text-sm">
        <Link href="/orders" className="text-sm font-medium text-slate-500 hover:text-slate-700">
          注文一覧に戻る
        </Link>
      </p>
    </div>
  )
}
