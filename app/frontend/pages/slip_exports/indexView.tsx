import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { Button, Card, Checkbox, Group, Table, Text } from '@mantine/core'
import { CheckCheck, ClipboardList, Printer } from 'lucide-react'
import Pager from '../../components/Pager'
import { StatusBadge, ScrollableTable } from '../../components/ui'
import { formatDateTime } from '../../lib/format'
import type { Pagination, ScreenPermissions } from '../../types'

export type SlipExportRun = {
  id: number
  boxes_count: number
  orders_count: number
  packed_at: string | null
  exported: boolean
  exportable: boolean
  exported_at: string | null
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function SlipExportListView({
  permissions,
  runs,
  pagination,
  selectedIds,
  allSelected,
  isSelectable,
  onToggle,
  onToggleAll,
  onExportOne,
  onBulkExport,
  onPageChange,
}: {
  permissions: ScreenPermissions
  runs: SlipExportRun[]
  pagination: Pagination
  selectedIds: number[]
  allSelected: boolean
  isSelectable: (run: SlipExportRun) => boolean
  onToggle: (id: number) => void
  onToggleAll: () => void
  onExportOne: (id: number) => void
  onBulkExport: () => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <PageTitle mb="xs">伝票出力</PageTitle>
      <Text c="dimmed" size="sm" mb="lg">
        箱割り番号ごとに伝票PDFを出力します。PDFは保存先フォルダの「出力日／箱割り番号」の中に、
        伝票ごとのPDFと番号分をまとめたPDFの両方を保存します。出力はバッチ処理で実行されます
      </Text>

      <Card withBorder radius="lg" padding="lg">
        <Group justify="space-between" mb="sm">
          <Text fw={600}>箱割り番号一覧（{pagination.total_count}件）</Text>
          {permissions.update && (
            <Button
              size="xs"
              leftSection={<CheckCheck size={15} />}
              disabled={selectedIds.length === 0}
              onClick={onBulkExport}
            >
              選択した{selectedIds.length}件を一括出力
            </Button>
          )}
        </Group>
        {runs.length === 0 ? (
          <Text c="dimmed" size="sm">
            箱割り番号はまだありません
          </Text>
        ) : (
          <ScrollableTable highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th w={36}>
                  <Checkbox
                    aria-label="未出力の箱割り番号をすべて選択"
                    checked={allSelected}
                    onChange={onToggleAll}
                  />
                </Table.Th>
                <Table.Th>箱割り番号</Table.Th>
                <Table.Th>伝票数</Table.Th>
                <Table.Th>注文件数</Table.Th>
                <Table.Th>箱割り日時</Table.Th>
                <Table.Th>出力状態</Table.Th>
                <Table.Th />
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {runs.map((run) => (
                <Table.Tr key={run.id}>
                  <Table.Td>
                    {isSelectable(run) && (
                      <Checkbox
                        aria-label={`箱割り番号 ${run.id} を選択`}
                        checked={selectedIds.includes(run.id)}
                        onChange={() => onToggle(run.id)}
                      />
                    )}
                  </Table.Td>
                  <Table.Td>{run.id}</Table.Td>
                  <Table.Td>{run.boxes_count}</Table.Td>
                  <Table.Td>{run.orders_count}</Table.Td>
                  <Table.Td>{formatDateTime(run.packed_at)}</Table.Td>
                  <Table.Td>
                    {run.exported ? (
                      <Group gap="xs" wrap="nowrap">
                        <StatusBadge status="exported" label="出力済" />
                        <Text size="xs" c="dimmed">
                          {formatDateTime(run.exported_at)}
                        </Text>
                      </Group>
                    ) : (
                      <StatusBadge status="unexported" label="未出力" />
                    )}
                  </Table.Td>
                  <Table.Td>
                    <Group gap="xs" wrap="nowrap">
                      <Button
                        component={Link}
                        href={`/slip_exports/${run.id}/picking_list`}
                        size="xs"
                        variant="default"
                        leftSection={<ClipboardList size={14} />}
                      >
                        ピッキングリスト
                      </Button>
                      {permissions.update && (
                        <Button
                          size="xs"
                          leftSection={<Printer size={14} />}
                          disabled={!run.exportable}
                          onClick={() => onExportOne(run.id)}
                        >
                          出力
                        </Button>
                      )}
                    </Group>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        )}
      </Card>

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
