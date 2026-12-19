import { Head, Link, router } from '@inertiajs/react'
import { Badge, Table } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import { formatDateTime } from '../../lib/format'
import type { Pagination } from '../../types'
import type { AiAgentRequest } from './types'

export default function AiAgentRequestsIndex({
  requests,
  pagination,
}: {
  requests: AiAgentRequest[]
  pagination: Pagination
}) {
  const movePage = (page: number) => {
    router.get('/ai_agent_requests', { page }, { preserveState: false })
  }

  return (
    <>
      <Head title="AIエージェント申請" />
      <PageTitle mb="lg">AIエージェント申請</PageTitle>
      <Table striped highlightOnHover>
        <Table.Thead>
          <Table.Tr>
            <Table.Th>申請日時</Table.Th>
            <Table.Th>対応案</Table.Th>
            <Table.Th>対象</Table.Th>
            <Table.Th>申請者</Table.Th>
            <Table.Th>状態</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {requests.map((request) => (
            <Table.Tr key={request.id}>
              <Table.Td>
                <Link href={`/ai_agent_requests/${request.id}`}>
                  {formatDateTime(request.created_at)}
                </Link>
              </Table.Td>
              <Table.Td>{request.title}</Table.Td>
              <Table.Td>{request.source_label}</Table.Td>
              <Table.Td>{request.requester_name}</Table.Td>
              <Table.Td>
                <Badge color={request.status_color}>{request.status_label}</Badge>
              </Table.Td>
            </Table.Tr>
          ))}
          {requests.length === 0 && (
            <Table.Tr>
              <Table.Td colSpan={5}>AIエージェントからの申請はありません</Table.Td>
            </Table.Tr>
          )}
        </Table.Tbody>
      </Table>
      <Pager pagination={pagination} onPageChange={movePage} />
    </>
  )
}
