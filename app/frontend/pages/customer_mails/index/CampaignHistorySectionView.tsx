import { Link } from '@inertiajs/react'
import { Button, Card, Paper, Table, Text } from '@mantine/core'
import { ScrollableTable } from '../../../components/ui'
import { formatDateTime, formatNumber } from '../../../lib/format'
import type { CampaignSummary } from './types'

// 送信履歴の一覧
export default function CampaignHistorySectionView({
  campaigns,
}: {
  campaigns: CampaignSummary[]
}) {
  return (
    <Card withBorder radius="lg" padding="lg">
      <Text fw={600} mb="sm">
        送信履歴
      </Text>
      {campaigns.length === 0 ? (
        <Text c="dimmed" size="sm">
          まだ送信履歴がありません
        </Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>送信日時</Table.Th>
                <Table.Th>件名</Table.Th>
                <Table.Th>宛先</Table.Th>
                <Table.Th>送信済み</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {campaigns.map((campaign) => (
                <Table.Tr key={campaign.id}>
                  <Table.Td>{formatDateTime(campaign.created_at)}</Table.Td>
                  <Table.Td>{campaign.subject}</Table.Td>
                  <Table.Td>{formatNumber(campaign.recipients_count)}件</Table.Td>
                  <Table.Td>{formatNumber(campaign.sent_count)}件</Table.Td>
                  <Table.Td>
                    <Button
                      component={Link}
                      href={`/customer_mails/${campaign.id}`}
                      size="xs"
                      variant="subtle"
                    >
                      詳細
                    </Button>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
    </Card>
  )
}
