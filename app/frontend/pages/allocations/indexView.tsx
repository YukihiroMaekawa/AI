import { Link } from '@inertiajs/react'
import { Alert, Badge, Button, Card, Checkbox, Group, Stack, Table, Text, Title } from '@mantine/core'
import { ArrowRight, CheckCheck, CircleCheck, TriangleAlert } from 'lucide-react'

export type PendingOrderRow = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  recipient_name: string
  delivery_date: string | null
  total_available: number
  sufficient: boolean
}

export type AllocationLine = {
  location_label: string
  shelf_label: string
  quantity: number
}

export type AllocatedOrderRow = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  recipient_name: string
  delivery_date: string | null
  slip_number: string | null
  lines: AllocationLine[]
}

export type AllocationResult = {
  allocated: string[]
  failed: { order_number: string; reason: string }[]
}

function ResultAlert({ result }: { result: AllocationResult }) {
  const hasFailed = result.failed.length > 0
  return (
    <Alert
      color={hasFailed ? 'yellow' : 'teal'}
      icon={hasFailed ? <TriangleAlert size={16} /> : <CircleCheck size={16} />}
      title={hasFailed ? '一括引当の結果' : '引当が完了しました'}
      mb="lg"
    >
      <Stack gap={2}>
        {result.allocated.length > 0 && (
          <Text size="sm">引当しました: {result.allocated.join(', ')}</Text>
        )}
        {result.failed.map((f) => (
          <Text size="sm" key={f.order_number}>
            {f.order_number}: {f.reason}
          </Text>
        ))}
      </Stack>
    </Alert>
  )
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function AllocationListView({
  pendingOrders,
  allocatedOrders,
  result,
  selectedIds,
  onToggle,
  onToggleAll,
  onAllocateOne,
  onBulkAllocate,
}: {
  pendingOrders: PendingOrderRow[]
  allocatedOrders: AllocatedOrderRow[]
  result: AllocationResult | null
  selectedIds: number[]
  onToggle: (id: number) => void
  onToggleAll: () => void
  onAllocateOne: (id: number) => void
  onBulkAllocate: () => void
}) {
  const selectableCount = pendingOrders.filter((o) => o.sufficient).length

  return (
    <div>
      <Title order={2} mb="xs">
        在庫引当
      </Title>
      <Text c="dimmed" size="sm" mb="lg">
        未出荷の注文はこの画面から個別・一括で引当できます。引当済みの注文は引き当てたロケーション・棚を表示します
      </Text>

      {result && <ResultAlert result={result} />}

      <Stack gap="lg">
        <Card withBorder radius="lg" padding="lg">
          <Group justify="space-between" mb="sm">
            <Text fw={600}>引当待ちの注文（{pendingOrders.length}件）</Text>
            <Button
              size="xs"
              leftSection={<CheckCheck size={15} />}
              disabled={selectedIds.length === 0}
              onClick={onBulkAllocate}
            >
              選択した{selectedIds.length}件を一括引当
            </Button>
          </Group>
          {pendingOrders.length === 0 ? (
            <Text c="dimmed" size="sm">
              対象の注文はありません
            </Text>
          ) : (
            <Table highlightOnHover>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th w={36}>
                    <Checkbox
                      aria-label="引当可能な注文をすべて選択"
                      checked={selectableCount > 0 && selectedIds.length === selectableCount}
                      onChange={onToggleAll}
                    />
                  </Table.Th>
                  <Table.Th>注文番号</Table.Th>
                  <Table.Th>商品</Table.Th>
                  <Table.Th>個数</Table.Th>
                  <Table.Th>出荷先</Table.Th>
                  <Table.Th>配送予定日</Table.Th>
                  <Table.Th>引当可能数</Table.Th>
                  <Table.Th>在庫</Table.Th>
                  <Table.Th />
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {pendingOrders.map((order) => (
                  <Table.Tr key={order.id}>
                    <Table.Td>
                      <Checkbox
                        aria-label={`${order.order_number} を選択`}
                        checked={selectedIds.includes(order.id)}
                        disabled={!order.sufficient}
                        onChange={() => onToggle(order.id)}
                      />
                    </Table.Td>
                    <Table.Td>{order.order_number}</Table.Td>
                    <Table.Td>{order.product_label}</Table.Td>
                    <Table.Td>{order.quantity}</Table.Td>
                    <Table.Td>{order.recipient_name}</Table.Td>
                    <Table.Td>{order.delivery_date}</Table.Td>
                    <Table.Td>{order.total_available}</Table.Td>
                    <Table.Td>
                      <Badge color={order.sufficient ? 'teal' : 'red'} variant="light">
                        {order.sufficient ? '足りる' : '不足'}
                      </Badge>
                    </Table.Td>
                    <Table.Td>
                      <Group gap="xs" wrap="nowrap">
                        <Button
                          size="xs"
                          disabled={!order.sufficient}
                          onClick={() => onAllocateOne(order.id)}
                        >
                          引当する
                        </Button>
                        <Button
                          component={Link}
                          href={`/orders/${order.id}/allocation`}
                          size="xs"
                          variant="subtle"
                          rightSection={<ArrowRight size={14} />}
                        >
                          プレビュー
                        </Button>
                      </Group>
                    </Table.Td>
                  </Table.Tr>
                ))}
              </Table.Tbody>
            </Table>
          )}
        </Card>

        <Card withBorder radius="lg" padding="lg">
          <Text fw={600} mb="sm">
            引当済みの注文（{allocatedOrders.length}件）
          </Text>
          {allocatedOrders.length === 0 ? (
            <Text c="dimmed" size="sm">
              対象の注文はありません
            </Text>
          ) : (
            <Table highlightOnHover>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th>注文番号</Table.Th>
                  <Table.Th>伝票番号</Table.Th>
                  <Table.Th>商品</Table.Th>
                  <Table.Th>個数</Table.Th>
                  <Table.Th>出荷先</Table.Th>
                  <Table.Th>配送予定日</Table.Th>
                  <Table.Th>引き当てたロケーション・棚</Table.Th>
                  <Table.Th />
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {allocatedOrders.map((order) => (
                  <Table.Tr key={order.id}>
                    <Table.Td>{order.order_number}</Table.Td>
                    <Table.Td>{order.slip_number}</Table.Td>
                    <Table.Td>{order.product_label}</Table.Td>
                    <Table.Td>{order.quantity}</Table.Td>
                    <Table.Td>{order.recipient_name}</Table.Td>
                    <Table.Td>{order.delivery_date}</Table.Td>
                    <Table.Td>
                      <Stack gap={2}>
                        {order.lines.map((line, i) => (
                          <Text size="sm" key={i}>
                            {line.location_label} / {line.shelf_label} ×{line.quantity}
                          </Text>
                        ))}
                      </Stack>
                    </Table.Td>
                    <Table.Td>
                      <Button
                        component={Link}
                        href={`/orders/${order.id}/allocation`}
                        size="xs"
                        variant="light"
                        rightSection={<ArrowRight size={14} />}
                      >
                        内訳を見る
                      </Button>
                    </Table.Td>
                  </Table.Tr>
                ))}
              </Table.Tbody>
            </Table>
          )}
        </Card>
      </Stack>
    </div>
  )
}
