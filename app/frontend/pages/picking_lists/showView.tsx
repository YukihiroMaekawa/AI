import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Button, Card, Group, Table, Text } from '@mantine/core'
import { Download } from 'lucide-react'
import { formatDateTime } from '../../lib/format'

export type PickingListRun = {
  id: number
  boxes_count: number
  orders_count: number
  total_quantity: number
  packed_at: string | null
}

export type PickingListRow = {
  location_code: string
  shelf_code: string
  shelf_label: string
  sku: string
  color: string | null
  size: string | null
  product_name: string
  lot_number: string | null
  expiry_date: string | null
  insert_item: boolean
  total_quantity: number
  slips: { slip_number: string; quantity: number }[]
}

// プレゼンテーションコンポーネント: props だけで描画し、集計や並び替えはしない
// （棚順の並びと合計はサーバー側の Shipping::PickingListBuilder が決める）
export default function PickingListView({
  packingRun,
  rows,
}: {
  packingRun: PickingListRun
  rows: PickingListRow[]
}) {
  return (
    <div>
      <Group justify="space-between" mb="xs">
        <PageTitle>ピッキングリスト</PageTitle>
        <Button
          component="a"
          href={`/slip_exports/${packingRun.id}/picking_list/pdf`}
          leftSection={<Download size={16} />}
        >
          PDFをダウンロード
        </Button>
      </Group>
      <Text c="dimmed" size="sm" mb="lg">
        箱割り番号 {packingRun.id}（伝票{packingRun.boxes_count}枚・注文{packingRun.orders_count}
        件・合計{packingRun.total_quantity}個、箱割り日時 {formatDateTime(packingRun.packed_at)}
        ）。棚の順に集めてください
      </Text>

      <Card withBorder radius="lg" padding="lg">
        {rows.length === 0 ? (
          <Text c="dimmed" size="sm">
            集める商品はありません
          </Text>
        ) : (
          <ScrollableTable highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>棚</Table.Th>
                <Table.Th>SKU</Table.Th>
                <Table.Th>ロット</Table.Th>
                <Table.Th>賞味期限</Table.Th>
                <Table.Th>合計数量</Table.Th>
                <Table.Th>伝票内訳</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {rows.map((row, i) => (
                <Table.Tr key={i}>
                  <Table.Td>{row.shelf_label}</Table.Td>
                  <Table.Td>
                    {row.sku} {row.product_name}
                    {[row.color, row.size].filter(Boolean).length > 0 &&
                      `（${[row.color, row.size].filter(Boolean).join(' / ')}）`}
                  </Table.Td>
                  <Table.Td>{row.insert_item ? '在庫なし' : (row.lot_number ?? '-')}</Table.Td>
                  <Table.Td>{row.insert_item ? '—' : (row.expiry_date ?? 'なし')}</Table.Td>
                  <Table.Td>{row.total_quantity}</Table.Td>
                  <Table.Td>
                    {row.slips.map((slip) => `${slip.slip_number} × ${slip.quantity}`).join('、')}
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        )}
      </Card>

      <Button component={Link} href="/slip_exports" variant="subtle" color="gray" mt="md">
        伝票出力一覧に戻る
      </Button>
    </div>
  )
}
