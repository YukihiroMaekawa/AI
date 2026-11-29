import { Head } from '@inertiajs/react'
import { useEffect, useRef, useState } from 'react'
import InspectionView, { InspectionData, InspectionMessage } from './inspectionView'

type CheckResponse = {
  result: 'ok' | 'ng'
  message: string
  inspection: InspectionData
}

// コンテナコンポーネント: 状態・カメラ・照合APIの通信を担当し、描画は View に委ねる
export default function OrderInspection({ inspection }: { inspection: InspectionData }) {
  const [data, setData] = useState<InspectionData>(inspection)
  const [code, setCode] = useState('')
  const [message, setMessage] = useState<InspectionMessage>(null)
  const [scanning, setScanning] = useState(false)
  const videoRef = useRef<HTMLVideoElement>(null)
  const streamRef = useRef<MediaStream | null>(null)

  const submitCode = async (value: string) => {
    const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
    const res = await fetch(`/shipment_boxes/${data.box_id}/inspection/check`, {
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
    <>
      <Head title="検品" />
      <InspectionView
        data={data}
        code={code}
        message={message}
        scanning={scanning}
        videoRef={videoRef}
        onCodeChange={setCode}
        onSubmitCode={() => void submitCode(code)}
        onStartCamera={() => void startCamera()}
        onStopCamera={stopCamera}
      />
    </>
  )
}
