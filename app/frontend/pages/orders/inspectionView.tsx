import { Link } from '@inertiajs/react'
import { RefObject } from 'react'
import { Alert, Badge, Button, Group, Paper, Stack, Text, TextInput, Title } from '@mantine/core'
import { Camera, CheckCircle2, ScanLine, XCircle } from 'lucide-react'

export type InspectionLine = {
  allocation_id: number
  product_code: string
  product_name: string
  location_label: string
  shelf_label: string
  quantity: number
  inspected: boolean
}

export type InspectionData = {
  box_id: number
  order_id: number
  order_number: string
  slip_number: string
  delivery_type_label: string
  lines: InspectionLine[]
  completed: boolean
}

export type InspectionMessage = { ok: boolean; text: string } | null

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、カメラや通信の処理は持たない
export default function InspectionView({
  data,
  code,
  message,
  scanning,
  videoRef,
  onCodeChange,
  onSubmitCode,
  onStartCamera,
  onStopCamera,
}: {
  data: InspectionData
  code: string
  message: InspectionMessage
  scanning: boolean
  videoRef: RefObject<HTMLVideoElement | null>
  onCodeChange: (value: string) => void
  onSubmitCode: () => void
  onStartCamera: () => void
  onStopCamera: () => void
}) {
  return (
    <div>
      <Title order={2} mb="xs">
        検品
      </Title>
      <Text c="dimmed" mb="lg">
        注文番号: {data.order_number} / 伝票番号: {data.slip_number} / 配送種別: {data.delivery_type_label}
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
          onChange={(e) => onCodeChange(e.target.value)}
          style={{ flex: 1, minWidth: 280 }}
        />
        <Button onClick={onSubmitCode} leftSection={<ScanLine size={16} />}>
          照合する
        </Button>
        {!scanning ? (
          <Button variant="default" onClick={onStartCamera} leftSection={<Camera size={16} />}>
            カメラで読み取る
          </Button>
        ) : (
          <Button color="red" onClick={onStopCamera}>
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

      <Button component={Link} href={`/shipment_boxes/${data.box_id}/delivery_slip`} variant="subtle" color="gray">
        配送伝票に戻る
      </Button>
    </div>
  )
}
