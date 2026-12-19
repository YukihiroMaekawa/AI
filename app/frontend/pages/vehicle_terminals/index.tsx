import { Head, Link, router } from '@inertiajs/react'
import { Button, Group, Paper, Table, Text } from '@mantine/core'
import { Plus } from 'lucide-react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import { confirmAction } from '../../lib/confirm'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import { ScrollableTable } from '../../components/ui'
import type { Pagination } from '../../types'

type VehicleTerminal = { id: number; terminal_code: string; truck_label: string }

export default function VehicleTerminalsIndex({
  vehicle_terminals,
  pagination,
}: {
  vehicle_terminals: VehicleTerminal[]
  pagination: Pagination
}) {
  const permissions = useScreenPermissions('vehicle_terminals')
  const destroy = (terminal: VehicleTerminal) =>
    confirmAction(`車両端末「${terminal.terminal_code}」を削除しますか？`, () =>
      router.delete(`/vehicle_terminals/${terminal.id}`),
    )

  return (
    <div>
      <Head title="車両端末マスター" />
      <Group justify="space-between" mb="lg">
        <PageTitle>車両端末マスター</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/vehicle_terminals/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>
      {vehicle_terminals.length === 0 ? (
        <Text c="dimmed">車両端末が登録されていません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>端末ID</Table.Th>
                <Table.Th>トラック</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {vehicle_terminals.map((terminal) => (
                <Table.Tr key={terminal.id}>
                  <Table.Td>{terminal.terminal_code}</Table.Td>
                  <Table.Td>{terminal.truck_label}</Table.Td>
                  <Table.Td>
                    <Group gap="xs" wrap="nowrap">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/vehicle_terminals/${terminal.id}/edit`}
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
                          onClick={() => destroy(terminal)}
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
        onPageChange={(page) => router.get('/vehicle_terminals', { page })}
      />
    </div>
  )
}
