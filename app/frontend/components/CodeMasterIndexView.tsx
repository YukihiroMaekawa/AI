import { Link } from '@inertiajs/react'
import { Button, Group, Paper, Table, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import { ScrollableTable } from './ui'
import PageTitle from './PageTitle'
import Pager from './Pager'
import SearchPanel from './SearchPanel'
import type { Pagination, ScreenPermissions } from '../types'

export type CodeMasterRecord = { id: number; code: string; name: string }
export type CodeMasterFilters = { code: string; name: string }

export default function CodeMasterIndexView({
  title,
  path,
  records,
  permissions,
  pagination,
  form,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  title: string
  path: string
  records: CodeMasterRecord[]
  permissions: ScreenPermissions
  pagination: Pagination
  form: CodeMasterFilters
  onFormChange: (form: CodeMasterFilters) => void
  onSearch: () => void
  onDelete: (record: CodeMasterRecord) => void
  onPageChange: (page: number) => void
}) {
  const masterName = title.replace('マスター', '')

  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>{title}</PageTitle>
        {permissions.create && (
          <Button component={Link} href={`${path}/new`} leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label={`${masterName}コード`}
          value={form.code}
          onChange={(e) => onFormChange({ ...form, code: e.target.value })}
        />
        <TextInput
          label="名称"
          value={form.name}
          onChange={(e) => onFormChange({ ...form, name: e.target.value })}
        />
      </SearchPanel>

      {records.length === 0 ? (
        <Text c="dimmed">該当する{masterName}がありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>{masterName}コード</Table.Th>
                <Table.Th>名称</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {records.map((record) => (
                <Table.Tr key={record.id}>
                  <Table.Td>{record.code}</Table.Td>
                  <Table.Td>{record.name}</Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="nowrap">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`${path}/${record.id}/edit`}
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
                          onClick={() => onDelete(record)}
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
