import { Link } from '@inertiajs/react'
import { Button, Group, Paper, Table, Text } from '@mantine/core'
import { Plus } from 'lucide-react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import type { Pagination, ScreenPermissions } from '../../types'

export type PackingInsertSetting = {
  id: number
  target_label: string
  target_name: string
  starts_on: string | null
  ends_on: string | null
  items: { label: string; quantity: number }[]
}

export default function PackingInsertSettingsIndexView({
  permissions,
  settings,
  pagination,
  onDelete,
  onPageChange,
}: {
  permissions: ScreenPermissions
  settings: PackingInsertSetting[]
  pagination: Pagination
  onDelete: (setting: PackingInsertSetting) => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>同梱物設定</PageTitle>
        {permissions.create && (
          <Button
            component={Link}
            href="/packing_insert_settings/new"
            leftSection={<Plus size={16} />}
          >
            新規登録
          </Button>
        )}
      </Group>
      <Text c="dimmed" size="sm" mb="md">
        注文登録日に有効な条件へ一致した同梱物を、箱割り時に1箱目へ追加します。
      </Text>

      {settings.length === 0 ? (
        <Text c="dimmed">同梱物設定はありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>対象</Table.Th>
                <Table.Th>期間（注文登録日）</Table.Th>
                <Table.Th>同梱物</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {settings.map((setting) => (
                <Table.Tr key={setting.id}>
                  <Table.Td>
                    {setting.target_label}：{setting.target_name}
                  </Table.Td>
                  <Table.Td>
                    {setting.starts_on ?? '開始日なし'} 〜 {setting.ends_on ?? '終了日なし'}
                  </Table.Td>
                  <Table.Td>
                    {setting.items.map((item) => `${item.label} × ${item.quantity}`).join('、')}
                  </Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="nowrap">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/packing_insert_settings/${setting.id}/edit`}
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
                          onClick={() => onDelete(setting)}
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
