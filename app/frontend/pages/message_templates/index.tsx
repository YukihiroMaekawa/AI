import { Head, Link, router } from '@inertiajs/react'
import { Button, Group, Paper, Table, Text } from '@mantine/core'
import { Plus } from 'lucide-react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import { confirmAction } from '../../lib/confirm'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import { ScrollableTable } from '../../components/ui'
import type { Pagination } from '../../types'

export type MessageTemplate = { id: number; content: string; active: boolean }

export default function MessageTemplatesIndex({
  message_templates,
  pagination,
  basePath,
  title,
  screenKey,
}: {
  message_templates: MessageTemplate[]
  pagination: Pagination
  basePath: string
  title: string
  screenKey: string
}) {
  const permissions = useScreenPermissions(screenKey)
  const destroy = (template: MessageTemplate) =>
    confirmAction('この定型文を削除しますか？', () => router.delete(`${basePath}/${template.id}`))

  return (
    <div>
      <Head title={title} />
      <Group justify="space-between" mb="lg">
        <PageTitle>{title}</PageTitle>
        {permissions.create && (
          <Button component={Link} href={`${basePath}/new`} leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>
      {message_templates.length === 0 ? (
        <Text c="dimmed">定型文が登録されていません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>定型文</Table.Th>
                <Table.Th>状態</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {message_templates.map((template) => (
                <Table.Tr key={template.id}>
                  <Table.Td>{template.content}</Table.Td>
                  <Table.Td>{template.active ? '有効' : '無効'}</Table.Td>
                  <Table.Td>
                    <Group gap="xs" wrap="nowrap">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`${basePath}/${template.id}/edit`}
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
                          onClick={() => destroy(template)}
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
      <Pager pagination={pagination} onPageChange={(page) => router.get(basePath, { page })} />
    </div>
  )
}
