import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Alert, Badge, Button, Group, Paper, Table, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { Pagination, ScreenPermissions } from '../../types'

export type RoleRow = {
  id: number
  name: string
  admin: boolean
  editable: boolean
  users_count: number
  screens_count: number
  screens_total: number
}

export type RoleFilters = { name: string }

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function RolesIndexView({
  permissions,
  roles,
  pagination,
  form,
  error,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  permissions: ScreenPermissions
  roles: RoleRow[]
  pagination: Pagination
  form: RoleFilters
  error?: string
  onFormChange: (form: RoleFilters) => void
  onSearch: () => void
  onDelete: (role: RoleRow) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>ロール権限</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/roles/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>

      {error && (
        <Alert color="red" variant="light" mb="md">
          {error}
        </Alert>
      )}

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="ロール名"
          value={form.name}
          onChange={(e) => onFormChange({ ...form, name: e.target.value })}
        />
      </SearchPanel>

      {roles.length === 0 ? (
        <Text c="dimmed">該当するロールがありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>ロール名</Table.Th>
                <Table.Th>種別</Table.Th>
                <Table.Th>アクセスできる画面</Table.Th>
                <Table.Th>ユーザー数</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {roles.map((role) => (
                <Table.Tr key={role.id}>
                  <Table.Td>{role.name}</Table.Td>
                  <Table.Td>
                    <Badge color={role.admin ? 'blue' : 'gray'} variant="light" radius="xl">
                      {role.admin ? '管理者' : 'カスタム'}
                    </Badge>
                  </Table.Td>
                  <Table.Td>
                    {role.screens_count} / {role.screens_total} 画面
                  </Table.Td>
                  <Table.Td>{role.users_count}</Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="nowrap">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/roles/${role.id}/edit`}
                          size="xs"
                          variant="subtle"
                        >
                          {role.editable ? '編集' : '権限を見る'}
                        </Button>
                      )}
                      {role.editable && permissions.destroy && (
                        <Button
                          size="xs"
                          variant="subtle"
                          color="red"
                          onClick={() => onDelete(role)}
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
