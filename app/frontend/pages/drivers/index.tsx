import { Head, Link, router } from '@inertiajs/react'
import { Button, Group, Paper, Table, Text } from '@mantine/core'
import { Plus } from 'lucide-react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import { confirmAction } from '../../lib/confirm'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import { ScrollableTable } from '../../components/ui'
import type { Pagination } from '../../types'

type Driver = { id: number; driver_code: string; name: string; phone: string | null }

export default function DriversIndex({
  drivers,
  pagination,
}: {
  drivers: Driver[]
  pagination: Pagination
}) {
  const permissions = useScreenPermissions('drivers')
  const destroy = (driver: Driver) =>
    confirmAction(`ドライバー「${driver.name}」を削除しますか？`, () =>
      router.delete(`/drivers/${driver.id}`),
    )

  return (
    <div>
      <Head title="ドライバーマスター" />
      <Group justify="space-between" mb="lg">
        <PageTitle>ドライバーマスター</PageTitle>
        {permissions.create && (
          <Button component={Link} href="/drivers/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>
      {drivers.length === 0 ? (
        <Text c="dimmed">ドライバーが登録されていません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>ドライバーID</Table.Th>
                <Table.Th>氏名</Table.Th>
                <Table.Th>電話番号</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {drivers.map((driver) => (
                <Table.Tr key={driver.id}>
                  <Table.Td>{driver.driver_code}</Table.Td>
                  <Table.Td>{driver.name}</Table.Td>
                  <Table.Td>{driver.phone}</Table.Td>
                  <Table.Td>
                    <Group gap="xs" wrap="nowrap">
                      {permissions.update && (
                        <Button
                          component={Link}
                          href={`/drivers/${driver.id}/edit`}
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
                          onClick={() => destroy(driver)}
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
      <Pager pagination={pagination} onPageChange={(page) => router.get('/drivers', { page })} />
    </div>
  )
}
