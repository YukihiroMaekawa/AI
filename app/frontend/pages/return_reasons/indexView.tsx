import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Button, Group, Paper, Table, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { Pagination, ScreenPermissions } from '../../types'

export type ReturnReason = {
  id: number
  code: string
  name: string
}

export type ReturnReasonFilters = { code: string; name: string }

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function ReturnReasonsIndexView({
  permissions,
  returnReasons,
  pagination,
  form,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  permissions: ScreenPermissions
  returnReasons: ReturnReason[]
  pagination: Pagination
  form: ReturnReasonFilters
  onFormChange: (form: ReturnReasonFilters) => void
  onSearch: () => void
  onDelete: (reason: ReturnReason) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>返品理由マスター</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/return_reasons/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="理由コード"
          value={form.code}
          onChange={(e) => onFormChange({ ...form, code: e.target.value })}
        />
        <TextInput
          label="名称"
          value={form.name}
          onChange={(e) => onFormChange({ ...form, name: e.target.value })}
        />
      </SearchPanel>

      {returnReasons.length === 0 ? (
        <Text c="dimmed">該当する返品理由がありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>理由コード</Table.Th>
                <Table.Th>名称</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {returnReasons.map((reason) => (
                <Table.Tr key={reason.id}>
                  <Table.Td>{reason.code}</Table.Td>
                  <Table.Td>{reason.name}</Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="nowrap">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/return_reasons/${reason.id}/edit`}
                          size="xs"
                          variant="subtle"
                        >
                          編集
                        </Button>
                      )}
                      {permissions.destroy && (
                        <Button
                          size="xs"
                          variant="subtle"
                          color="red"
                          onClick={() => onDelete(reason)}
                        >
                          削除
                        </Button>
                      )}
                    </Group>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
