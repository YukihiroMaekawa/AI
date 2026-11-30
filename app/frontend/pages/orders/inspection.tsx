import { Head } from '@inertiajs/react'
import { useEffect, useRef, useState } from 'react'
import { useQrScanner } from '../../lib/useQrScanner'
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

// コンテナコンポーネント: 状態・照合APIの通信を担当し、描画は View に委ねる。
// カメラ読み取りは useQrScanner フックが担い、ここでは対象と読み取り結果だけを扱う
export default function OrderInspection({ inspection }: { inspection: InspectionData }) {
  const [data, setData] = useState<InspectionData>(inspection)
  const [slipCode, setSlipCode] = useState('')
  const [shelfCode, setShelfCode] = useState('')
  const [pendingLine, setPendingLine] = useState<InspectionLine | null>(null)
  const [message, setMessage] = useState<InspectionMessage>(null)
  const shelfInputRef = useRef<HTMLInputElement>(null)
  const lookupCodeRef = useRef('')
  const {
    videoRef,
    scanning,
    start: startScanner,
    stop: stopScanner,
  } = useQrScanner<Exclude<ScanTarget, null>>((text) => setMessage({ ok: false, text }))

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

  const startCamera = (target: Exclude<ScanTarget, null>) =>
    startScanner(target, (value) => {
      if (target === 'slip') {
        setSlipCode(value)
        shelfInputRef.current?.focus()
      } else {
        setShelfCode(value)
      }
    })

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
        onStartCamera={startCamera}
        onStopCamera={stopScanner}
      />
    </>
  )
}
