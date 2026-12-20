import { Head, router } from '@inertiajs/react'
import { useEffect, useRef, useState, type FormEvent } from 'react'
import { Button, Group, Paper, Stack, Table, Text, TextInput, Title } from '@mantine/core'
import PageTitle from '../../components/PageTitle'

type Performance = {
  product_code: string
  product_name: string
  venue_name: string
  checked_in_count: number
}

type DetectedBarcode = {
  rawValue: string
}

type BarcodeDetectorLike = {
  detect: (source: HTMLVideoElement) => Promise<DetectedBarcode[]>
}

type BarcodeDetectorConstructor = new (options: { formats: string[] }) => BarcodeDetectorLike

export default function TicketCheckIns({ performances }: { performances: Performance[] }) {
  const [ticketCode, setTicketCode] = useState('')
  const [cameraActive, setCameraActive] = useState(false)
  const [cameraError, setCameraError] = useState('')
  const [submitting, setSubmitting] = useState(false)
  const videoRef = useRef<HTMLVideoElement>(null)
  const streamRef = useRef<MediaStream | null>(null)
  const frameRef = useRef<number | null>(null)
  const submittingRef = useRef(false)
  const cameraActiveRef = useRef(false)
  const checkInRef = useRef<(code: string) => void>(() => undefined)

  const stopCamera = () => {
    cameraActiveRef.current = false
    if (frameRef.current !== null) cancelAnimationFrame(frameRef.current)
    frameRef.current = null
    streamRef.current?.getTracks().forEach((track) => track.stop())
    streamRef.current = null
    if (videoRef.current) videoRef.current.srcObject = null
    setCameraActive(false)
  }

  const checkIn = (code: string) => {
    const normalizedCode = code.trim()
    if (!normalizedCode || submittingRef.current) return

    submittingRef.current = true
    setSubmitting(true)
    stopCamera()
    router.post(
      '/ticket_check_ins/check_in',
      { ticket_code: normalizedCode },
      {
        onFinish: () => {
          submittingRef.current = false
          setSubmitting(false)
          setTicketCode('')
        },
      },
    )
  }
  checkInRef.current = checkIn

  const startCamera = async () => {
    const detectorConstructor = (
      window as Window & {
        BarcodeDetector?: BarcodeDetectorConstructor
      }
    ).BarcodeDetector
    if (!navigator.mediaDevices?.getUserMedia || !detectorConstructor) {
      setCameraError(
        'このブラウザーではQRコードをカメラで読み取れません。コードを入力してください。',
      )
      return
    }

    setCameraError('')
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        audio: false,
        video: { facingMode: { ideal: 'environment' } },
      })
      streamRef.current = stream
      const video = videoRef.current
      if (!video) {
        stopCamera()
        return
      }

      video.srcObject = stream
      await video.play()
      const detector = new detectorConstructor({ formats: ['qr_code'] })
      cameraActiveRef.current = true
      setCameraActive(true)

      const scan = async () => {
        if (!cameraActiveRef.current || submittingRef.current) return
        try {
          if (video.readyState >= HTMLMediaElement.HAVE_CURRENT_DATA) {
            const [barcode] = await detector.detect(video)
            if (!cameraActiveRef.current || submittingRef.current) return
            if (barcode?.rawValue) {
              checkInRef.current(barcode.rawValue)
              return
            }
          }
        } catch {
          setCameraError('QRコードを読み取れませんでした。もう一度お試しください。')
          stopCamera()
          return
        }

        frameRef.current = requestAnimationFrame(() => void scan())
      }
      void scan()
    } catch {
      stopCamera()
      setCameraError('カメラを起動できません。カメラの使用を許可してください。')
    }
  }

  useEffect(
    () => () => {
      if (frameRef.current !== null) cancelAnimationFrame(frameRef.current)
      streamRef.current?.getTracks().forEach((track) => track.stop())
    },
    [],
  )

  const submitManually = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault()
    checkIn(ticketCode)
  }

  return (
    <div>
      <Head title="入場チェックイン" />
      <PageTitle>入場チェックイン</PageTitle>
      <Stack>
        <Paper withBorder radius="md" p="md">
          <Stack>
            <Title order={2}>チケットをチェックイン</Title>
            <form onSubmit={submitManually}>
              <Group align="flex-end">
                <TextInput
                  label="チケットQRコード"
                  value={ticketCode}
                  onChange={(event) => setTicketCode(event.currentTarget.value)}
                  autoComplete="off"
                  required
                  style={{ flex: 1 }}
                />
                <Button type="submit" loading={submitting}>
                  入場を記録
                </Button>
              </Group>
            </form>
            <Group>
              <Button
                variant="default"
                onClick={cameraActive ? stopCamera : startCamera}
                disabled={submitting}
              >
                {cameraActive ? 'カメラを停止' : 'カメラでQRを読み取る'}
              </Button>
              {cameraError && (
                <Text c="red" role="alert">
                  {cameraError}
                </Text>
              )}
            </Group>
            <video
              ref={videoRef}
              muted
              playsInline
              aria-label="QRコード読み取りカメラ"
              style={{
                display: cameraActive ? 'block' : 'none',
                maxWidth: '100%',
                width: 480,
              }}
            />
          </Stack>
        </Paper>
        <Paper withBorder radius="md" p="md">
          <Stack>
            <Title order={2}>公演別入場者数</Title>
            <Table.ScrollContainer minWidth={520}>
              <Table striped highlightOnHover>
                <Table.Thead>
                  <Table.Tr>
                    <Table.Th>公演コード</Table.Th>
                    <Table.Th>公演名</Table.Th>
                    <Table.Th>会場</Table.Th>
                    <Table.Th ta="right">入場者数</Table.Th>
                  </Table.Tr>
                </Table.Thead>
                <Table.Tbody>
                  {performances.map((performance) => (
                    <Table.Tr key={performance.product_code}>
                      <Table.Td>{performance.product_code}</Table.Td>
                      <Table.Td>{performance.product_name}</Table.Td>
                      <Table.Td>{performance.venue_name}</Table.Td>
                      <Table.Td ta="right">{performance.checked_in_count}人</Table.Td>
                    </Table.Tr>
                  ))}
                  {performances.length === 0 && (
                    <Table.Tr>
                      <Table.Td colSpan={4}>QRコード方式の公演はありません。</Table.Td>
                    </Table.Tr>
                  )}
                </Table.Tbody>
              </Table>
            </Table.ScrollContainer>
          </Stack>
        </Paper>
      </Stack>
    </div>
  )
}
