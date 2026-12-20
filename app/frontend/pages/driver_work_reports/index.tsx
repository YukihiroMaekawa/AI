import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import { Badge, Button, Group, Paper, Select, Stack, Table, Text } from '@mantine/core'
import { DateInput } from '@mantine/dates'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import { ScrollableTable } from '../../components/ui'
import { formatDateTime } from '../../lib/format'
import type { Pagination } from '../../types'

type Driver = { id: number; driver_code: string; name: string }
type InspectionResult = { name: string; passed: boolean; note: string | null }
type WorkRow = {
  id: number
  driver_id: number
  driver_code: string
  driver_name: string
  vehicle_number: string
  started_at: string
  ended_at: string | null
  working_seconds: number
  breaks: { started_at: string; ended_at: string | null }[]
  inspection: InspectionResult[]
}

function durationLabel(seconds: number) {
  const hours = Math.floor(seconds / 3600)
  const minutes = Math.floor((seconds % 3600) / 60)
  return `${hours}時間${minutes}分`
}

export default function DriverWorkReportsIndex({
  report,
  rows,
  drivers,
  pagination,
}: {
  report: {
    date: string
    period: 'day' | 'month'
    driver_id: string | null
    total_working_seconds: number
    session_count: number
    failed_inspection_count: number
  }
  rows: WorkRow[]
  drivers: Driver[]
  pagination: Pagination
}) {
  const [date, setDate] = useState<string | null>(report.date)
  const [period, setPeriod] = useState(report.period)
  const [driverId, setDriverId] = useState<string | null>(report.driver_id)

  const apply = (page?: number) => {
    router.get(
      '/driver_work_reports',
      {
        date: date || undefined,
        period,
        driver_id: driverId || undefined,
        page,
      },
      { preserveState: true },
    )
  }

  return (
    <div>
      <Head title="ドライバー勤務・点検" />
      <PageTitle mb="lg">ドライバー勤務・車両点検</PageTitle>
      <Paper withBorder radius="md" p="md" mb="lg">
        <Group align="end">
          <Select
            label="集計単位"
            data={[
              { value: 'day', label: '日別' },
              { value: 'month', label: '月別' },
            ]}
            value={period}
            onChange={(value) => value && setPeriod(value as 'day' | 'month')}
            w={140}
          />
          <DateInput label="対象日" value={date} onChange={setDate} valueFormat="YYYY-MM-DD" />
          <Select
            label="ドライバー"
            data={drivers.map((driver) => ({
              value: String(driver.id),
              label: `${driver.driver_code} ${driver.name}`,
            }))}
            value={driverId}
            onChange={setDriverId}
            clearable
            searchable
            w={260}
          />
          <Button onClick={() => apply()}>表示</Button>
        </Group>
      </Paper>
      <Group mb="lg" grow>
        <Paper withBorder radius="md" p="md">
          <Text size="sm" c="dimmed">
            勤務時間合計
          </Text>
          <Text fw={700} size="xl">
            {durationLabel(report.total_working_seconds)}
          </Text>
        </Paper>
        <Paper withBorder radius="md" p="md">
          <Text size="sm" c="dimmed">
            勤務記録
          </Text>
          <Text fw={700} size="xl">
            {report.session_count}件
          </Text>
        </Paper>
        <Paper withBorder radius="md" p="md">
          <Text size="sm" c="dimmed">
            要確認の点検
          </Text>
          <Text fw={700} size="xl">
            {report.failed_inspection_count}件
          </Text>
        </Paper>
      </Group>
      {rows.length === 0 ? (
        <Text c="dimmed">対象期間の勤務記録がありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>ドライバー</Table.Th>
                <Table.Th>車両</Table.Th>
                <Table.Th>勤務開始</Table.Th>
                <Table.Th>勤務終了</Table.Th>
                <Table.Th>休憩</Table.Th>
                <Table.Th>勤務時間</Table.Th>
                <Table.Th>出発前点検</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {rows.map((row) => (
                <Table.Tr key={row.id}>
                  <Table.Td>
                    {row.driver_name} ({row.driver_code})
                  </Table.Td>
                  <Table.Td>{row.vehicle_number}</Table.Td>
                  <Table.Td>{formatDateTime(row.started_at)}</Table.Td>
                  <Table.Td>{row.ended_at ? formatDateTime(row.ended_at) : '勤務中'}</Table.Td>
                  <Table.Td>
                    <Stack gap={2}>
                      {row.breaks.map((workBreak) => (
                        <Text key={workBreak.started_at} size="sm">
                          {formatDateTime(workBreak.started_at)} –{' '}
                          {workBreak.ended_at ? formatDateTime(workBreak.ended_at) : '休憩中'}
                        </Text>
                      ))}
                      {row.breaks.length === 0 && '—'}
                    </Stack>
                  </Table.Td>
                  <Table.Td>{durationLabel(row.working_seconds)}</Table.Td>
                  <Table.Td>
                    <Stack gap={4}>
                      {row.inspection.map((result) => (
                        <Group key={result.name} gap="xs" wrap="nowrap">
                          <Badge color={result.passed ? 'green' : 'red'}>
                            {result.passed ? '良好' : '要確認'}
                          </Badge>
                          <Text size="sm">
                            {result.name}
                            {result.note ? `: ${result.note}` : ''}
                          </Text>
                        </Group>
                      ))}
                      {row.inspection.length === 0 && '未実施'}
                    </Stack>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
      <Pager pagination={pagination} onPageChange={apply} />
    </div>
  )
}
