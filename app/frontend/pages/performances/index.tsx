import { Head, Link, router } from '@inertiajs/react'
import { Button, Group, Paper, Table, Text } from '@mantine/core'
import { Plus } from 'lucide-react'
import { ScrollableTable } from '../../components/ui'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import { confirmAction } from '../../lib/confirm'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import type { Pagination } from '../../types'

type Performance = {
  id: number
  code: string
  tour_label: string
  venue_label: string
  starts_at_label: string
  ticket_capacity: number
}

export default function PerformancesIndex({
  performances,
  pagination,
}: {
  performances: Performance[]
  pagination: Pagination
}) {
  const permissions = useScreenPermissions('performances')
  const destroy = (performance: Performance) =>
    confirmAction(`公演「${performance.code}」を削除しますか？`, () =>
      router.delete(`/performances/${performance.id}`),
    )

  return (
    <>
      <Head title="公演マスター" />
      <Group justify="space-between" mb="lg">
        <PageTitle>公演マスター</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/performances/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>
      {performances.length === 0 ? (
        <Text c="dimmed">公演がありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>ツアー</Table.Th>
                <Table.Th>公演コード</Table.Th>
                <Table.Th>会場</Table.Th>
                <Table.Th>日時</Table.Th>
                <Table.Th>定員</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {performances.map((performance) => (
                <Table.Tr key={performance.id}>
                  <Table.Td>{performance.tour_label}</Table.Td>
                  <Table.Td>{performance.code}</Table.Td>
                  <Table.Td>{performance.venue_label}</Table.Td>
                  <Table.Td>{performance.starts_at_label}</Table.Td>
                  <Table.Td>{performance.ticket_capacity}</Table.Td>
                  <Table.Td>
                    <Group gap={2} wrap="nowrap">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/performances/${performance.id}/edit`}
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
                          onClick={() => destroy(performance)}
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
      <Pager
        pagination={pagination}
        onPageChange={(page) => router.get('/performances', { page })}
      />
    </>
  )
}
