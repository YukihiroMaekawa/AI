import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { RefObject } from 'react'
import { Alert, Badge, Button, Group, Paper, Stack, Text, TextInput } from '@mantine/core'
import { Camera, CheckCircle2, ScanLine, XCircle } from 'lucide-react'

export type InspectionLine = {
  allocation_id: number
  sku: string
  color: string | null
  size: string | null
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
  order_numbers_label: string
  slip_number: string
  delivery_type_label: string
  lines: InspectionLine[]
  completed: boolean
}

export type InspectionMessage = { ok: boolean; text: string } | null

export type ScanTarget = 'slip' | 'shelf' | null

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、カメラや通信の処理は持たない
export default function InspectionView({
  data,
  slipCode,
  shelfCode,
  pendingLine,
  message,
  checking,
  scanning,
  videoRef,
  shelfInputRef,
  onSlipCodeChange,
  onShelfCodeChange,
  onSubmitCheck,
  onStartCamera,
  onStopCamera,
}: {
  data: InspectionData
  slipCode: string
  shelfCode: string
  pendingLine: InspectionLine | null
  message: InspectionMessage
  checking: boolean
  scanning: ScanTarget
  videoRef: RefObject<HTMLVideoElement | null>
  shelfInputRef: RefObject<HTMLInputElement | null>
  onSlipCodeChange: (value: string) => void
  onShelfCodeChange: (value: string) => void
  onSubmitCheck: () => void
  onStartCamera: (target: Exclude<ScanTarget, null>) => void
  onStopCamera: () => void
}) {
  return (
    <div>
      <PageTitle mb="xs">検品</PageTitle>
      <Text c="dimmed" mb="lg">
        注文番号: {data.order_numbers_label} / 伝票番号: {data.slip_number} / 配送種別:{' '}
        {data.delivery_type_label}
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

      <Paper withBorder radius="md" p="md" mb="lg">
        <Stack gap="md">
          <div>
            <Text fw={600} mb="xs">
              1. 伝票QRを読み取る
            </Text>
            <Group align="flex-end">
              <TextInput
                placeholder="伝票QRコードの内容を手入力（CHK1:...）"
                value={slipCode}
                onChange={(e) => onSlipCodeChange(e.target.value)}
                style={{ flex: 1, minWidth: 280 }}
              />
              {scanning === 'slip' ? (
                <Button color="red" onClick={onStopCamera}>
                  カメラを止める
                </Button>
              ) : (
                <Button
                  variant="default"
                  onClick={() => onStartCamera('slip')}
                  leftSection={<Camera size={16} />}
                >
                  カメラで読み取る
                </Button>
              )}
            </Group>
          </div>

          {pendingLine && (
            <Alert color="blue" variant="light">
              対象明細: {pendingLine.sku} {pendingLine.product_name}
              {[pendingLine.color, pendingLine.size].filter(Boolean).length > 0 &&
                `（${[pendingLine.color, pendingLine.size].filter(Boolean).join(' / ')}）`}
              （{pendingLine.location_label} / {pendingLine.shelf_label} / 数量:{' '}
              {pendingLine.quantity}）— この棚のQRを読み取ってください
            </Alert>
          )}

          <div>
            <Text fw={600} mb="xs">
              2. 棚QRを読み取る
            </Text>
            <Group align="flex-end">
              <TextInput
                ref={shelfInputRef}
                placeholder="棚QRコードの内容を手入力（SHELF1:...）"
                value={shelfCode}
                onChange={(e) => onShelfCodeChange(e.target.value)}
                style={{ flex: 1, minWidth: 280 }}
              />
              {scanning === 'shelf' ? (
                <Button color="red" onClick={onStopCamera}>
                  カメラを止める
                </Button>
              ) : (
                <Button
                  variant="default"
                  onClick={() => onStartCamera('shelf')}
                  leftSection={<Camera size={16} />}
                >
                  カメラで読み取る
                </Button>
              )}
              <Button
                onClick={onSubmitCheck}
                leftSection={<ScanLine size={16} />}
                loading={checking}
                disabled={!slipCode || !shelfCode || checking}
              >
                照合する
              </Button>
            </Group>
          </div>

          {scanning && (
            <video ref={videoRef} className="w-full max-w-md rounded-lg border" playsInline muted />
          )}
        </Stack>
      </Paper>

      <Stack gap="sm" mb="lg">
        {data.lines.map((line) => (
          <Paper key={line.allocation_id} withBorder radius="md" p="md">
            <Group justify="space-between" wrap="nowrap">
              <div>
                <Text fw={600}>
                  {line.sku} {line.product_name}
                  {[line.color, line.size].filter(Boolean).length > 0 &&
                    `（${[line.color, line.size].filter(Boolean).join(' / ')}）`}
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

      <Button
        component={Link}
        href={`/shipment_boxes/${data.box_id}/delivery_slip`}
        variant="subtle"
        color="gray"
      >
        配送伝票に戻る
      </Button>
    </div>
  )
}
