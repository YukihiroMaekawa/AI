import { Alert, Button, Card, Group, Table, Text } from '@mantine/core'
import { BarChart } from '@mantine/charts'
import { ScrollableTable } from '../../components/ui'
import type { StatusInfo } from '../../types'

export type AiChartEntry = {
  type: string
  title: string
  unit: string
  labels: string[]
  values: number[]
}

export type AiTableEntry = {
  title: string
  columns: string[]
  rows: (string | number)[][]
}

export type AiProposalEntry = {
  id: number
  kind_label: string
  summary: string
  pending: boolean
  result_message: string | null
} & StatusInfo

// 回答に添付されたグラフの表示（データの組み立てはサーバー側）
export function ChartAttachment({ chart }: { chart: AiChartEntry }) {
  const data = chart.labels.map((label, index) => ({
    label,
    value: chart.values[index] ?? 0,
  }))
  return (
    <Card withBorder radius="md" padding="md" mt="sm">
      <Text fw={600} size="sm" mb="sm">
        {chart.title}（{chart.unit}）
      </Text>
      <BarChart
        h={220}
        data={data}
        dataKey="label"
        series={[{ name: 'value', label: chart.title, color: 'teal.6' }]}
        tickLine="none"
        gridAxis="y"
      />
    </Card>
  )
}

// 回答に添付された表の表示
export function TableAttachment({ table }: { table: AiTableEntry }) {
  return (
    <Card withBorder radius="md" padding="md" mt="sm">
      <Text fw={600} size="sm" mb="sm">
        {table.title}
      </Text>
      <ScrollableTable striped>
        <Table.Thead>
          <Table.Tr>
            {table.columns.map((column) => (
              <Table.Th key={column}>{column}</Table.Th>
            ))}
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {table.rows.map((row, rowIndex) => (
            <Table.Tr key={rowIndex}>
              {row.map((cell, cellIndex) => (
                <Table.Td key={cellIndex}>
                  {typeof cell === 'number' ? cell.toLocaleString() : cell}
                </Table.Td>
              ))}
            </Table.Tr>
          ))}
        </Table.Tbody>
      </ScrollableTable>
    </Card>
  )
}

// AIの操作提案。pending のときだけ確認・却下ボタンを出す
// （実行可否の判定はサーバーの pending フラグ）
export function ProposalCard({
  proposal,
  onExecuteProposal,
  onRejectProposal,
}: {
  proposal: AiProposalEntry
  onExecuteProposal: (id: number, summary: string) => void
  onRejectProposal: (id: number) => void
}) {
  return (
    <Alert color="blue" title={`操作の提案: ${proposal.kind_label}`} mt="sm">
      <Text size="sm">{proposal.summary}</Text>
      <Text size="xs" c="dimmed" mt={4}>
        状態: {proposal.status_label}
        {proposal.result_message ? `（${proposal.result_message}）` : ''}
      </Text>
      {proposal.pending && (
        <Group mt="sm">
          <Button size="xs" onClick={() => onExecuteProposal(proposal.id, proposal.summary)}>
            確認して実行
          </Button>
          <Button size="xs" variant="default" onClick={() => onRejectProposal(proposal.id)}>
            却下
          </Button>
        </Group>
      )}
    </Alert>
  )
}
