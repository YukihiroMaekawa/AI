import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import { Alert, Badge, Button, Group, Paper, Table, Text, TextInput } from '@mantine/core'
import { Plus } from 'lucide-react'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { Pagination, ScreenPermissions } from '../../types'

export type UserRow = {
  id: number
  email: string
  name: string
  role_id: number
  role_name: string
  active: boolean
  active_label: string
  confirmed: boolean
  confirmed_label: string
  can_reissue_confirmation: boolean
  is_current_user: boolean
}

export type UserFilters = { email: string; name: string }

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function UsersIndexView({
  permissions,
  users,
  pagination,
  form,
  error,
  onFormChange,
  onSearch,
  onDelete,
  onReissueConfirmation,
  onPageChange,
}: {
  permissions: ScreenPermissions
  users: UserRow[]
  pagination: Pagination
  form: UserFilters
  error?: string
  onFormChange: (form: UserFilters) => void
  onSearch: () => void
  onDelete: (user: UserRow) => void
  onReissueConfirmation: (user: UserRow) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>ユーザー管理</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/users/new" leftSection={<Plus size={16} />}>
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
          label="メールアドレス"
          value={form.email}
          onChange={(e) => onFormChange({ ...form, email: e.target.value })}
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
                <Table.Th>メールアドレス</Table.Th>
                <Table.Th>名前</Table.Th>
                <Table.Th>ロール</Table.Th>
                <Table.Th>状態</Table.Th>
                <Table.Th>認証</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {users.map((user) => (
                <Table.Tr key={user.id}>
                  <Table.Td>{user.email}</Table.Td>
                  <Table.Td>{user.name}</Table.Td>
                  <Table.Td>{user.role_name}</Table.Td>
                  <Table.Td>
                    <Badge color={user.active ? 'teal' : 'gray'} variant="light" radius="xl">
                      {user.active_label}
                    </Badge>
                  </Table.Td>
                  <Table.Td>
                    <Badge color={user.confirmed ? 'teal' : 'orange'} variant="light" radius="xl">
                      {user.confirmed_label}
                    </Badge>
                  </Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="nowrap">
                      {user.can_reissue_confirmation && permissions.update && (
                        <Button
                          size="xs"
                          variant="subtle"
                          onClick={() => onReissueConfirmation(user)}
                        >
                          認証リンク再発行
                        </Button>
                      )}
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/users/${user.id}/edit`}
                          size="xs"
                          variant="subtle"
                        >
                          編集
                        </Button>
                      )}
                      {!user.is_current_user && permissions.destroy && (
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
