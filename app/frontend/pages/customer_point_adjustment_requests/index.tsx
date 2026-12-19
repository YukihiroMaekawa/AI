import { Head, Link, router } from '@inertiajs/react'
import { Badge, Button, Group, Table } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import { formatDateTime } from '../../lib/format'
import type { Pagination } from '../../types'
import type { PointAdjustmentRequest } from './types'

export default function PointAdjustmentRequestIndex({
  requests,
  pagination,
}: {
  requests: PointAdjustmentRequest[]
  pagination: Pagination
}) {
  const movePage = (page: number) => {
    router.get('/point_adjustment_requests', { page }, { preserveState: false })
  }

  return (
    <>
      <Head title="ポイント増減申請" />
      <Group justify="space-between" mb="lg">
        <PageTitle>ポイント増減申請</PageTitle>
        <Button component={Link} href="/customers">
          顧客一覧へ
        </Button>
      </Group>
      <Table striped highlightOnHover>
        <Table.Thead>
          <Table.Tr>
            <Table.Th>申請日時</Table.Th>
            <Table.Th>顧客</Table.Th>
            <Table.Th>増減</Table.Th>
            <Table.Th>申請者</Table.Th>
            <Table.Th>承認者</Table.Th>
            <Table.Th>状態</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {requests.map((request) => (
            <Table.Tr key={request.id}>
              <Table.Td>
                <Link href={`/point_adjustment_requests/${request.id}`}>
                  {formatDateTime(request.created_at)}
                </Link>
              </Table.Td>
              <Table.Td>
                {request.customer_code} {request.customer_name}
              </Table.Td>
              <Table.Td>
                {request.direction_label} {request.points}pt
              </Table.Td>
              <Table.Td>{request.requester_name}</Table.Td>
              <Table.Td>{request.approver_name}</Table.Td>
              <Table.Td>
                <Badge color={request.status_color}>{request.status_label}</Badge>
              </Table.Td>
            </Table.Tr>
          ))}
          {requests.length === 0 && (
            <Table.Tr>
              <Table.Td colSpan={6}>ポイント増減申請はありません</Table.Td>
            </Table.Tr>
          )}
        </Table.Tbody>
      </Table>
      <Pager pagination={pagination} onPageChange={movePage} />
    </>
  )
}
