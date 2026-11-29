import { Head, Link } from '@inertiajs/react'
import { useEffect, useRef, useState } from 'react'

type Line = {
  allocation_id: number
  product_code: string
  product_name: string
  location_label: string
  shelf_label: string
  quantity: number
  inspected: boolean
}

type Inspection = {
  order_id: number
  order_number: string
  slip_number: string
  lines: Line[]
  completed: boolean
}

type CheckResponse = {
  result: 'ok' | 'ng'
  message: string
  inspection: Inspection
}

export default function OrderInspection({ inspection }: { inspection: Inspection }) {
  const [data, setData] = useState<Inspection>(inspection)
  const [code, setCode] = useState('')
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null)
  const [scanning, setScanning] = useState(false)
  const videoRef = useRef<HTMLVideoElement>(null)
  const streamRef = useRef<MediaStream | null>(null)

  const submitCode = async (value: string) => {
    const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
    const res = await fetch(`/orders/${data.order_id}/inspection/check`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': token || '' },
      body: JSON.stringify({ code: value }),
    })
    const json = (await res.json()) as CheckResponse
    setData(json.inspection)
    setMessage({ ok: json.result === 'ok', text: json.message })
    if (json.result === 'ok') setCode('')
  }

  const stopCamera = () => {
    streamRef.current?.getTracks().forEach((t) => t.stop())
    streamRef.current = null
    setScanning(false)
  }

  const startCamera = async () => {
    // BarcodeDetector は対応ブラウザのみ。未対応の場合は手入力を使う。
    const Detector = (window as unknown as { BarcodeDetector?: new (o: object) => { detect: (v: HTMLVideoElement) => Promise<{ rawValue: string }[]> } }).BarcodeDetector
    if (!Detector || !navigator.mediaDevices?.getUserMedia) {
      setMessage({ ok: false, text: 'このブラウザはカメラ読み取りに対応していません。コードを手入力してください。' })
      return
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment' } })
      streamRef.current = stream
      setScanning(true)
      if (videoRef.current) {
        videoRef.current.srcObject = stream
        await videoRef.current.play()
      }
      const detector = new Detector({ formats: ['qr_code'] })
      const tick = async () => {
        if (!streamRef.current || !videoRef.current) return
        try {
          const codes = await detector.detect(videoRef.current)
          if (codes.length > 0) {
            stopCamera()
            void submitCode(codes[0].rawValue)
            return
          }
        } catch {
          // 読み取り失敗は無視して続行
        }
        setTimeout(() => void tick(), 400)
      }
      void tick()
    } catch {
      setMessage({ ok: false, text: 'カメラを起動できませんでした。コードを手入力してください。' })
      setScanning(false)
    }
  }

  useEffect(() => stopCamera, [])

  return (
    <div>
      <Head title="検品" />
      <h1 className="mb-2 text-2xl font-bold tracking-tight text-slate-900">検品</h1>
      <p className="mb-6 text-slate-600">
        注文番号: {data.order_number} / 伝票番号: {data.slip_number}
      </p>

      {data.completed && (
        <div className="mb-6 rounded border border-green-300 bg-green-50 p-4 font-semibold text-green-700">
          検品完了: 全ての明細が検品済みです
        </div>
      )}

      {message && (
        <div
          className={`mb-6 rounded border p-4 ${
            message.ok
              ? 'border-green-300 bg-green-50 text-green-700'
              : 'border-red-300 bg-red-50 text-red-700'
          }`}
        >
          {message.text}
        </div>
      )}

      <div className="mb-6 flex flex-wrap items-center gap-3">
        <input
          className="min-w-72 flex-1 rounded-lg border-slate-300 px-3 py-2 shadow-sm focus:border-brand-500 focus:ring-brand-500"
          placeholder="QRコードの内容を手入力（CHK1:...）"
          value={code}
          onChange={(e) => setCode(e.target.value)}
        />
        <button
          onClick={() => void submitCode(code)}
          className="rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 disabled:opacity-40"
        >
          照合する
        </button>
        {!scanning ? (
          <button onClick={() => void startCamera()} className="rounded-lg bg-slate-800 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-slate-700 disabled:opacity-40">
            カメラで読み取る
          </button>
        ) : (
          <button onClick={stopCamera} className="rounded-lg bg-rose-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-rose-500 disabled:opacity-40">
            カメラを止める
          </button>
        )}
      </div>

      {scanning && (
        <video ref={videoRef} className="mb-6 w-full max-w-md rounded border" playsInline muted />
      )}

      <div className="space-y-3">
        {data.lines.map((line) => (
          <div
            key={line.allocation_id}
            className="flex items-center justify-between rounded border border-slate-200 p-4"
          >
            <div>
              <p className="font-semibold">
                {line.product_code} {line.product_name}
              </p>
              <p className="text-sm text-slate-600">
                {line.location_label} / {line.shelf_label} / 数量: {line.quantity}
              </p>
            </div>
            <span
              className={`rounded px-3 py-1 text-sm font-semibold ${
                line.inspected ? 'bg-green-100 text-green-700' : 'bg-slate-100 text-slate-500'
              }`}
            >
              {line.inspected ? '検品済み' : '未検品'}
            </span>
          </div>
        ))}
      </div>

      <p className="mt-6 text-sm">
        <Link href={`/orders/${data.order_id}/delivery_slip`} className="text-sm font-medium text-slate-500 hover:text-slate-700">
          配送伝票に戻る
        </Link>
      </p>
    </div>
  )
}
