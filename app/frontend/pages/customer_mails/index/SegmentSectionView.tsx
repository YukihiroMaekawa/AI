import { Badge, Button, Card, Checkbox, Group, Paper, Table, Text, TextInput } from '@mantine/core'
import { Search } from 'lucide-react'
import { ScrollableTable } from '../../../components/ui'
import { formatDateTime, formatNumber } from '../../../lib/format'
import type { Candidate, SegmentConditions } from './types'

// 宛先セグメントの条件入力と候補一覧
export default function SegmentSectionView({
  candidates,
  candidatesTotal,
  candidatesHiddenCount,
  expiringSoonDays,
  maxRank,
  form,
  selectedIds,
  allSelected,
  onFormChange,
  onSearch,
  onToggle,
  onToggleAll,
}: {
  candidates: Candidate[]
  candidatesTotal: number
  candidatesHiddenCount: number
  expiringSoonDays: number
  maxRank: number
  form: SegmentConditions
  selectedIds: number[]
  allSelected: boolean
  onFormChange: (form: SegmentConditions) => void
  onSearch: () => void
  onToggle: (id: number) => void
  onToggleAll: () => void
}) {
  const mailableCount = candidates.filter((candidate) => candidate.mailable).length

  return (
    <Card withBorder radius="lg" padding="lg" mb="lg">
      <Text fw={600} mb="sm">
        宛先セグメント
      </Text>
      <form
        onSubmit={(e) => {
          e.preventDefault()
          onSearch()
        }}
      >
        <Group align="flex-end">
          <TextInput
            label="ポイント残高（以上）"
            type="number"
            min={0}
            value={form.min_point_balance}
            onChange={(e) => onFormChange({ ...form, min_point_balance: e.target.value })}
          />
          <Checkbox
            label={`${expiringSoonDays}日以内に失効するポイントあり`}
            checked={form.has_expiring_points === 'true'}
            onChange={(e) =>
              onFormChange({
                ...form,
                has_expiring_points: e.currentTarget.checked ? 'true' : '',
              })
            }
            pb={8}
          />
          <TextInput
            label="注文件数（以上）"
            type="number"
            min={0}
            value={form.min_orders_count}
            onChange={(e) => onFormChange({ ...form, min_orders_count: e.target.value })}
          />
          <TextInput
            label="ランク（以上）"
            type="number"
            min={1}
            max={maxRank}
            value={form.min_rank}
            onChange={(e) => onFormChange({ ...form, min_rank: e.target.value })}
          />
          <TextInput
            label="最終注文から（日以上）"
            type="number"
            min={0}
            value={form.last_order_before_days}
            onChange={(e) => onFormChange({ ...form, last_order_before_days: e.target.value })}
          />
          <Checkbox
            label="未注文の顧客も含める"
            checked={form.include_never_ordered === 'true'}
            onChange={(e) =>
              onFormChange({
                ...form,
                include_never_ordered: e.currentTarget.checked ? 'true' : '',
              })
            }
            pb={8}
          />
          <Button type="submit" variant="default" leftSection={<Search size={16} />}>
            絞り込む
          </Button>
        </Group>
      </form>

      <Text size="sm" c="dimmed" mt="md" mb="xs">
        候補 {candidatesTotal}件／表示 {candidates.length}件（送信可能 {mailableCount}件）／ 選択中{' '}
        {selectedIds.length}件
      </Text>
      {candidates.length === 0 ? (
        <Text c="dimmed" size="sm">
          条件に合う顧客がいません
        </Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th w={36}>
                  <Checkbox
                    aria-label="送信可能な顧客をすべて選択"
                    checked={allSelected}
                    onChange={onToggleAll}
                  />
                </Table.Th>
                <Table.Th>顧客コード</Table.Th>
                <Table.Th>名称</Table.Th>
                <Table.Th>メール</Table.Th>
                <Table.Th>ポイント残高</Table.Th>
                <Table.Th>ランク</Table.Th>
                <Table.Th>注文件数</Table.Th>
                <Table.Th>最終注文日</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {candidates.map((candidate) => (
                <Table.Tr key={candidate.id}>
                  <Table.Td>
                    <Checkbox
                      aria-label={`${candidate.code} を選択`}
                      checked={selectedIds.includes(candidate.id)}
                      disabled={!candidate.mailable}
                      onChange={() => onToggle(candidate.id)}
                    />
                  </Table.Td>
                  <Table.Td>{candidate.code}</Table.Td>
                  <Table.Td>{candidate.name}</Table.Td>
                  <Table.Td>
                    {candidate.mailable ? (
                      candidate.email
                    ) : (
                      <Badge color="gray" variant="light">
                        メール未登録（対象外）
                      </Badge>
                    )}
                  </Table.Td>
                  <Table.Td>{formatNumber(candidate.point_balance)}pt</Table.Td>
                  <Table.Td>{candidate.rank_label}</Table.Td>
                  <Table.Td>{formatNumber(candidate.orders_count)}</Table.Td>
                  <Table.Td>
                    {candidate.last_ordered_at
                      ? formatDateTime(candidate.last_ordered_at).slice(0, 10)
                      : '未注文'}
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
      {candidatesHiddenCount > 0 && (
        <Text c="dimmed" size="sm" mt="sm">
          顧客コード順に {candidates.length} 件を表示しています（他 {candidatesHiddenCount}{' '}
          件）。表示されていない候補は送信対象に含まれません。条件を絞ってください
        </Text>
      )}
    </Card>
  )
}
