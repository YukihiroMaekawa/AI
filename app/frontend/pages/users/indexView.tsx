import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Alert, Badge, Button, Group, Paper, Table, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { Pagination } from '../../types'

export type UserRow = {
  id: number
  login_id: string
  name: string
  role_id: number
  role_name: string
  active: boolean
  active_label: string
  is_current_user: boolean
}

export type UserFilters = { login_id: string; name: string }

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function UsersIndexView({
  users,
  pagination,
  form,
  error,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
}: {
  users: UserRow[]
  pagination: Pagination
  form: UserFilters
  error?: string
  onFormChange: (form: UserFilters) => void
  onSearch: () => void
  onDelete: (user: UserRow) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>ユーザー管理</PageTitle>
        <Button component={Link} href="/users/new" leftSection={<Plus size={16} />}>
          新規登録
        </Button>
      </Group>

      {error && (
        <Alert color="red" variant="light" mb="md">
          {error}
        </Alert>
      )}

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="ログインID"
          value={form.login_id}
          onChange={(e) => onFormChange({ ...form, login_id: e.target.value })}
        />
        <TextInput
          label="名前"
          value={form.name}
          onChange={(e) => onFormChange({ ...form, name: e.target.value })}
        />
      </SearchPanel>

      {users.length === 0 ? (
        <Text c="dimmed">該当するユーザーがありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>ログインID</Table.Th>
                <Table.Th>名前</Table.Th>
                <Table.Th>ロール</Table.Th>
                <Table.Th>状態</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {users.map((user) => (
                <Table.Tr key={user.id}>
                  <Table.Td>{user.login_id}</Table.Td>
                  <Table.Td>{user.name}</Table.Td>
                  <Table.Td>{user.role_name}</Table.Td>
                  <Table.Td>
                    <Badge color={user.active ? 'teal' : 'gray'} variant="light" radius="xl">
                      {user.active_label}
                    </Badge>
                  </Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="nowrap">
                      <Button
                        component={Link}
                        href={`/users/${user.id}/edit`}
                        size="xs"
                        variant="subtle"
                      >
                        編集
                      </Button>
                      {!user.is_current_user && (
                        <Button
                          size="xs"
                          variant="subtle"
                          color="red"
                          onClick={() => onDelete(user)}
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
