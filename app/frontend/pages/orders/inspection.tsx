import { Head } from '@inertiajs/react'
import { useEffect, useRef, useState } from 'react'
import InspectionView, {
  InspectionData,
  InspectionLine,
  InspectionMessage,
  ScanTarget,
} from './inspectionView'

type CheckResponse = {
  result: 'ok' | 'ng'
  message: string
  inspection: InspectionData
}

type LookupResponse = {
  result: 'ok' | 'ng'
  message?: string
  line: InspectionLine | null
}

async function postJson(url: string, body: Record<string, string>): Promise<unknown> {
  const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
  const res = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': token || '' },
    body: JSON.stringify(body),
  })
  return res.json()
}

// コンテナコンポーネント: 状態・カメラ・照合APIの通信を担当し、描画は View に委ねる
export default function OrderInspection({ inspection }: { inspection: InspectionData }) {
  const [data, setData] = useState<InspectionData>(inspection)
  const [slipCode, setSlipCode] = useState('')
  const [shelfCode, setShelfCode] = useState('')
  const [pendingLine, setPendingLine] = useState<InspectionLine | null>(null)
  const [message, setMessage] = useState<InspectionMessage>(null)
  const [scanning, setScanning] = useState<ScanTarget>(null)
  const videoRef = useRef<HTMLVideoElement>(null)
  const streamRef = useRef<MediaStream | null>(null)
  const shelfInputRef = useRef<HTMLInputElement>(null)
  const lookupCodeRef = useRef('')

  // 伝票QRの読み取り値はそのままサーバーへ送り、対象明細を返してもらう。
  // ペイロード形式の知識はサーバー側だけが持ち、フロントは形式を知らない。
  useEffect(() => {
    const code = slipCode
    if (!code) {
      lookupCodeRef.current = ''
      setPendingLine(null)
      return
    }
    const timer = setTimeout(() => {
      lookupCodeRef.current = code
      void (async () => {
        const json = (await postJson(`/shipment_boxes/${data.box_id}/inspection/lookup`, {
          slip_code: code,
        })) as LookupResponse
        // 応答が返るまでの間にコードが変わっていたら古い結果は捨てる
        if (lookupCodeRef.current === code) setPendingLine(json.line)
      })()
    }, 300)
    return () => clearTimeout(timer)
  }, [slipCode, data.box_id])

  const submitCheck = async () => {
    const json = (await postJson(`/shipment_boxes/${data.box_id}/inspection/check`, {
      slip_code: slipCode,
      shelf_code: shelfCode,
    })) as CheckResponse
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
    const Detector = (
      window as unknown as {
        BarcodeDetector?: new (o: object) => {
          detect: (v: HTMLVideoElement) => Promise<{ rawValue: string }[]>
        }
      }
    ).BarcodeDetector
    if (!Detector || !navigator.mediaDevices?.getUserMedia) {
      setMessage({
        ok: false,
        text: 'このブラウザはカメラ読み取りに対応していません。コードを手入力してください。',
      })
      return
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: 'environment' },
      })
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
