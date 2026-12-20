import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { Button, Group, Paper, Stack, Text, Title } from '@mantine/core'
import { ClipboardCheck, Download } from 'lucide-react'
import HandlingBadges from '../../components/HandlingBadges'
import type { HandlingBadge } from '../../types'

type SlipLine = {
  sku: string
  color: string | null
  size: string | null
  product_name: string
  location_label: string
  shelf_label: string
  quantity: number
  qr_svg: string | null
  insert_item?: boolean
  handling_badges: HandlingBadge[]
}

export type Slip = {
  box_id: number
  order_id: number
  order_number: string
  order_numbers_label: string
  slip_number: string
  delivery_type_label: string
  handling_badges: HandlingBadge[]
  carrier_label: string
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_date: string
  lines: SlipLine[]
}

// プレゼンテーションコンポーネント: props だけで描画し、状態や通信は持たない
export default function DeliverySlipView({ slip }: { slip: Slip }) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>配送伝票</PageTitle>
        <Group gap="sm">
          <Button
            component={Link}
            href={`/shipment_boxes/${slip.box_id}/inspection`}
            variant="default"
            leftSection={<ClipboardCheck size={16} />}
          >
            検品する
          </Button>
          <Button
            component="a"
            href={`/shipment_boxes/${slip.box_id}/delivery_slip/pdf`}
            leftSection={<Download size={16} />}
          >
            PDFをダウンロード
          </Button>
        </Group>
      </Group>

      <Paper withBorder radius="md" p="md" mb="lg">
        <Text mb={4}>
          伝票番号:{' '}
          <Text span fw={700}>
            {slip.slip_number}
          </Text>
        </Text>
        <Text mb={4}>注文番号: {slip.order_numbers_label}</Text>
        <Group gap="xs" mb={4}>
          <Text>配送種別: {slip.delivery_type_label}</Text>
          <HandlingBadges badges={slip.handling_badges} />
        </Group>
        <Text mb={4}>配送業者: {slip.carrier_label}</Text>
        <Text>配送予定日: {slip.delivery_date}</Text>
      </Paper>

      <Paper withBorder radius="md" p="md" mb="lg">
        <Title order={4} mb="sm">
          お届け先
        </Title>
        <Text>{slip.recipient_name}</Text>
        <Text>{slip.recipient_address}</Text>
        {slip.recipient_phone && <Text>電話: {slip.recipient_phone}</Text>}
      </Paper>

      <Title order={4} mb="sm">
        箱の中身
      </Title>
      <Stack gap="sm" mb="lg">
        {slip.lines.map((line, i) => (
          <Paper key={i} withBorder radius="md" p="md">
            <Group justify="space-between" wrap="nowrap">
              <div>
                <Group gap="xs">
                  <Text fw={600}>
                    {line.sku} {line.product_name}
                    {[line.color, line.size].filter(Boolean).length > 0 &&
                      `（${[line.color, line.size].filter(Boolean).join(' / ')}）`}
                  </Text>
                  {line.insert_item && (
                    <Text size="sm" c="teal">
                      同梱物
                    </Text>
                  )}
                  <HandlingBadges badges={line.handling_badges} />
                </Group>
                {!line.insert_item && (
                  <Text size="sm" c="dimmed">
                    {line.location_label} / {line.shelf_label}
                  </Text>
                )}
                <Text size="sm">数量: {line.quantity}</Text>
              </div>
              {line.qr_svg && (
                <div
                  className="h-24 w-24 shrink-0 [&>svg]:h-full [&>svg]:w-full"
                  dangerouslySetInnerHTML={{ __html: line.qr_svg }}
                />
              )}
            </Group>
          </Paper>
        ))}
      </Stack>

      <Button component={Link} href="/orders" variant="subtle" color="gray">
        注文一覧に戻る
      </Button>
    </div>
  )
}
