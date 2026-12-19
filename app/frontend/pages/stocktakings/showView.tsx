import { Link } from '@inertiajs/react'
import { Button, Group, NumberInput, Paper, Stack, Table, Text } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import { ScrollableTable, StatusBadge } from '../../components/ui'
import { errText } from '../../lib/format'
import type { PageErrors, ScreenPermissions } from '../../types'

export type StocktakingLine = {
  id: number
  sku: string
  product_label: string
  shelf_label: string
  lot_number: string | null
  expiry_date: string | null
  book_quantity: number
  allocated_quantity: number
  counted_quantity: number | null
  difference: number | null
  difference_label: string
}

export type StocktakingDetail = {
  id: number
  warehouse_label: string
  status: string
  status_label: string
  lines_count: number
  counted_count: number
  difference_count: number
  created_at: string
  completed_at: string | null
  cancelled_at: string | null
  editable: boolean
  completable: boolean
  cancellable: boolean
  lines: StocktakingLine[]
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
// （差異・操作可否はサーバー側の判定結果を表示するだけ）
export default function StocktakingShowView({
  permissions,
  stocktaking,
  counts,
  errors,
  onCountChange,
  onSave,
  onComplete,
  onCancel,
}: {
  permissions: ScreenPermissions
  stocktaking: StocktakingDetail
  counts: Record<number, string>
  errors: PageErrors
  onCountChange: (lineId: number, value: string) => void
  onSave: () => void
  onComplete: () => void
  onCancel: () => void
}) {
  const canEdit = permissions.update && stocktaking.editable

  return (
    <div>
      <Group justify="space-between" mb="lg">
        <Group gap="sm">
          <PageTitle>棚卸し #{stocktaking.id}</PageTitle>
          <StatusBadge status={stocktaking.status} label={stocktaking.status_label} />
        </Group>
        <Button component={Link} href="/stocktakings" variant="subtle" color="gray">
          一覧に戻る
        </Button>
      </Group>

      {errText(errors.base) && (
        <Text size="sm" c="red" mb="md">
          {errText(errors.base)}
        </Text>
      )}

      <Paper withBorder radius="md" p="lg" mb="lg">
        <Stack gap="xs">
          <Text>倉庫: {stocktaking.warehouse_label}</Text>
          <Text>開始日時: {new Date(stocktaking.created_at).toLocaleString('ja-JP')}</Text>
          <Text>
            実数入力: {stocktaking.counted_count} / {stocktaking.lines_count}件（差異あり{' '}
            {stocktaking.difference_count}件）
          </Text>
          {stocktaking.completed_at && (
            <Text>確定日時: {new Date(stocktaking.completed_at).toLocaleString('ja-JP')}</Text>
          )}
          {stocktaking.cancelled_at && (
            <Text>取消日時: {new Date(stocktaking.cancelled_at).toLocaleString('ja-JP')}</Text>
          )}
        </Stack>
      </Paper>

      <Text size="sm" c="dimmed" mb="sm">
        実数を入力して保存すると、帳簿数との差異が表示されます。確定すると差異が在庫へ反映され、在庫移動台帳にも「棚卸し」として記録されます。反映後の在庫数が引当済み数を下回る場合は確定できません。
      </Text>

      {stocktaking.lines.length === 0 ? (
        <Text c="dimmed">対象倉庫に在庫がありません。</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }} mb="lg">
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>商品</Table.Th>
                <Table.Th>棚</Table.Th>
                <Table.Th>ロット</Table.Th>
                <Table.Th>帳簿数</Table.Th>
                <Table.Th>引当済み数</Table.Th>
                <Table.Th>実数</Table.Th>
                <Table.Th>差異</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {stocktaking.lines.map((line) => (
                <Table.Tr key={line.id}>
                  <Table.Td>{line.product_label}</Table.Td>
                  <Table.Td>{line.shelf_label}</Table.Td>
                  <Table.Td>
                    {line.lot_number ?? '-'}
                    {line.expiry_date && (
                      <Text size="xs" c="dimmed">
                        期限 {line.expiry_date}
                      </Text>
                    )}
                  </Table.Td>
                  <Table.Td>{line.book_quantity}</Table.Td>
                  <Table.Td>{line.allocated_quantity}</Table.Td>
                  <Table.Td>
                    <NumberInput
                      aria-label={`実数 ${line.sku}`}
                      value={counts[line.id] ?? ''}
                      onChange={(value) => onCountChange(line.id, String(value))}
                      disabled={!canEdit}
                      min={0}
                      allowDecimal={false}
                      w={110}
                    />
                  </Table.Td>
                  <Table.Td>{line.difference_label}</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}

      {canEdit && (
        <Group gap="sm">
          <Button variant="default" onClick={onSave}>
            実数を保存
          </Button>
          <Button onClick={onComplete}>確定する</Button>
          {stocktaking.cancellable && (
            <Button variant="default" color="red" onClick={onCancel}>
              棚卸しを取り消す
            </Button>
          )}
        </Group>
      )}
    </div>
  )
}
