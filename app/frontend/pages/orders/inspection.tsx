import { Head } from '@inertiajs/react'
import { useEffect, useRef, useState } from 'react'
import InspectionView, { InspectionData, InspectionLine, InspectionMessage, ScanTarget } from './inspectionView'

type CheckResponse = {
  result: 'ok' | 'ng'
  message: string
  inspection: InspectionData
}

// 伝票QRのペイロード（CHK1:注文番号:商品コード:ロケーションコード:棚コード:引当ID）から
// 対象明細を特定する。あくまで画面表示用で、最終判定はサーバー側で行う。
function findLine(data: InspectionData, slipCode: string): InspectionLine | null {
  const parts = slipCode.trim().split(':')
  if (parts.length !== 6 || parts[0] !== 'CHK1') return null
  const allocationId = Number(parts[5])
  return data.lines.find((line) => line.allocation_id === allocationId) ?? null
}

// コンテナコンポーネント: 状態・カメラ・照合APIの通信を担当し、描画は View に委ねる
export default function OrderInspection({ inspection }: { inspection: InspectionData }) {
  const [data, setData] = useState<InspectionData>(inspection)
  const [slipCode, setSlipCode] = useState('')
  const [shelfCode, setShelfCode] = useState('')
  const [message, setMessage] = useState<InspectionMessage>(null)
  const [scanning, setScanning] = useState<ScanTarget>(null)
  const videoRef = useRef<HTMLVideoElement>(null)
  const streamRef = useRef<MediaStream | null>(null)
  const shelfInputRef = useRef<HTMLInputElement>(null)

  const pendingLine = findLine(data, slipCode)

  const submitCheck = async () => {
    const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
    const res = await fetch(`/shipment_boxes/${data.box_id}/inspection/check`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': token || '' },
      body: JSON.stringify({ slip_code: slipCode, shelf_code: shelfCode }),
    })
    const json = (await res.json()) as CheckResponse
    setData(json.inspection)
    setMessage({ ok: json.result === 'ok', text: json.message })
    if (json.result === 'ok') {
      setSlipCode('')
      setShelfCode('')
    }
  }

  const stopCamera = () => {
    streamRef.current?.getTracks().forEach((t) => t.stop())
    streamRef.current = null
    setScanning(null)
  }

  const startCamera = async (target: Exclude<ScanTarget, null>) => {
    // BarcodeDetector は対応ブラウザのみ。未対応の場合は手入力を使う。
    const Detector = (window as unknown as { BarcodeDetector?: new (o: object) => { detect: (v: HTMLVideoElement) => Promise<{ rawValue: string }[]> } }).BarcodeDetector
    if (!Detector || !navigator.mediaDevices?.getUserMedia) {
      setMessage({ ok: false, text: 'このブラウザはカメラ読み取りに対応していません。コードを手入力してください。' })
      return
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment' } })
      streamRef.current = stream
      setScanning(target)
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
            const value = codes[0].rawValue
            stopCamera()
            if (target === 'slip') {
              setSlipCode(value)
              shelfInputRef.current?.focus()
            } else {
              setShelfCode(value)
            }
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
      setScanning(null)
    }
  }

  useEffect(() => stopCamera, [])

  return (
    <>
      <Head title="検品" />
      <InspectionView
        data={data}
        slipCode={slipCode}
        shelfCode={shelfCode}
        pendingLine={pendingLine}
        message={message}
        scanning={scanning}
        videoRef={videoRef}
        shelfInputRef={shelfInputRef}
        onSlipCodeChange={setSlipCode}
        onShelfCodeChange={setShelfCode}
        onSubmitCheck={() => void submitCheck()}
        onStartCamera={(target) => void startCamera(target)}
        onStopCamera={stopCamera}
      />
    </>
  )
}
