import { Link } from '@inertiajs/react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import type { Pagination, ScreenPermissions } from '../../types'
import { Badge, Button, Group, Paper, Table, Text } from '@mantine/core'
import { Plus } from 'lucide-react'

export type WebhookSummary = {
  id: number
  name: string
  url: string
  enabled: boolean
  events_count: number
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function WebhooksIndexView({
  permissions,
  webhooks,
  onDelete,
  pagination,
  onPageChange,
}: {
  permissions: ScreenPermissions
  webhooks: WebhookSummary[]
  onDelete: (webhook: WebhookSummary) => void
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>Webhook管理</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/webhooks/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>
      {webhooks.length === 0 ? (
        <Text c="dimmed">Webhookが登録されていません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>名前</Table.Th>
                <Table.Th>URL</Table.Th>
                <Table.Th>状態</Table.Th>
                <Table.Th>対象イベント数</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {webhooks.map((webhook) => (
                <Table.Tr key={webhook.id}>
                  <Table.Td>{webhook.name}</Table.Td>
                  <Table.Td>{webhook.url}</Table.Td>
                  <Table.Td>
                    <Badge color={webhook.enabled ? 'green' : 'gray'}>
                      {webhook.enabled ? '有効' : '無効'}
                    </Badge>
                  </Table.Td>
                  <Table.Td>{webhook.events_count}</Table.Td>
                  <Table.Td>
                    <Group gap="xs">
                      <Button
                        component={Link}
                        href={`/webhooks/${webhook.id}`}
                        size="xs"
                        variant="subtle"
                      >
                        詳細
                      </Button>
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/webhooks/${webhook.id}/edit`}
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
                          onClick={() => onDelete(webhook)}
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
