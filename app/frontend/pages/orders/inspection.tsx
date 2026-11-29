import { Head, Link } from '@inertiajs/react'
import { useEffect, useRef, useState } from 'react'
import { Alert, Badge, Button, Group, Paper, Stack, Text, TextInput, Title } from '@mantine/core'
import { Camera, CheckCircle2, ScanLine, XCircle } from 'lucide-react'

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
      <Title order={2} mb="xs">
        検品
      </Title>
      <Text c="dimmed" mb="lg">
        注文番号: {data.order_number} / 伝票番号: {data.slip_number}
      </Text>

      {data.completed && (
        <Alert color="teal" icon={<CheckCircle2 size={16} />} mb="lg">
          検品完了: 全ての明細が検品済みです
        </Alert>
      )}

      {message && (
        <Alert
          color={message.ok ? 'teal' : 'red'}
          icon={message.ok ? <CheckCircle2 size={16} /> : <XCircle size={16} />}
          mb="lg"
        >
          {message.text}
        </Alert>
      )}

      <Group align="flex-end" mb="lg">
        <TextInput
          placeholder="QRコードの内容を手入力（CHK1:...）"
          value={code}
          onChange={(e) => setCode(e.target.value)}
          style={{ flex: 1, minWidth: 280 }}
        />
        <Button onClick={() => void submitCode(code)} leftSection={<ScanLine size={16} />}>
          照合する
        </Button>
        {!scanning ? (
          <Button variant="default" onClick={() => void startCamera()} leftSection={<Camera size={16} />}>
            カメラで読み取る
          </Button>
        ) : (
          <Button color="red" onClick={stopCamera}>
            カメラを止める
          </Button>
        )}
      </Group>

      {scanning && (
        <video ref={videoRef} className="mb-6 w-full max-w-md rounded-lg border" playsInline muted />
      )}

      <Stack gap="sm" mb="lg">
        {data.lines.map((line) => (
          <Paper key={line.allocation_id} withBorder radius="md" p="md">
            <Group justify="space-between" wrap="nowrap">
              <div>
                <Text fw={600}>
                  {line.product_code} {line.product_name}
                </Text>
                <Text size="sm" c="dimmed">
                  {line.location_label} / {line.shelf_label} / 数量: {line.quantity}
                </Text>
              </div>
              <Badge color={line.inspected ? 'teal' : 'gray'} variant="light" size="lg">
                {line.inspected ? '検品済み' : '未検品'}
              </Badge>
            </Group>
          </Paper>
        ))}
      </Stack>

      <Button component={Link} href={`/orders/${data.order_id}/delivery_slip`} variant="subtle" color="gray">
        配送伝票に戻る
      </Button>
    </div>
  )
}
