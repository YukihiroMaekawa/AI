import { Card, Grid, Group, Text } from '@mantine/core'
import { AreaChart, BarChart, DonutChart } from '@mantine/charts'
import { statusChartColors } from '../../components/ui'

export type DailyOrder = { date: string; orders: number }
export type StatusBreakdownItem = { status: string; name: string; value: number }
export type MonthlyOrder = { month: string; orders: number }

// 日別注文件数とステータス内訳のグラフ。色は表示知識としてフロントが持つ
export function DailyAndStatusCharts({
  dailyOrders,
  statusBreakdown,
  totalOrders,
}: {
  dailyOrders: DailyOrder[]
  statusBreakdown: StatusBreakdownItem[]
  totalOrders: number
}) {
  const donutData = statusBreakdown.map((item) => ({
    name: item.name,
    value: item.value,
    color: statusChartColors[item.status] || 'gray.5',
  }))

  return (
    <Grid mb="lg">
      <Grid.Col span={{ base: 12, lg: 8 }}>
        <Card withBorder radius="lg" padding="lg" h="100%">
          <Text fw={600} mb="md">
            日別の注文件数（直近14日）
          </Text>
          <AreaChart
            h={260}
            data={dailyOrders}
            dataKey="date"
            series={[{ name: 'orders', label: '注文件数', color: 'blue.6' }]}
            curveType="monotone"
            tickLine="none"
            gridAxis="y"
          />
        </Card>
      </Grid.Col>
      <Grid.Col span={{ base: 12, lg: 4 }}>
        <Card withBorder radius="lg" padding="lg" h="100%">
          <Text fw={600} mb="md">
            注文ステータスの内訳
          </Text>
          <DonutChart
            data={donutData}
            chartLabel={`全 ${totalOrders} 件`}
            size={190}
            thickness={22}
            mx="auto"
          />
          <Group justify="center" gap="lg" mt="md">
            {donutData.map((item) => (
              <Group key={item.name} gap={6}>
                <span
                  style={{
                    width: 9,
                    height: 9,
                    borderRadius: '50%',
                    background: `var(--mantine-color-${item.color.replace('.', '-')})`,
                    display: 'inline-block',
                  }}
                />
                <Text size="xs" c="dimmed">
                  {item.name} {item.value}
                </Text>
              </Group>
            ))}
          </Group>
        </Card>
      </Grid.Col>
    </Grid>
  )
}

// 月別注文件数のグラフ
export function MonthlyOrdersChart({ monthlyOrders }: { monthlyOrders: MonthlyOrder[] }) {
  return (
    <Card withBorder radius="lg" padding="lg" h="100%">
      <Text fw={600} mb="md">
        月別の注文件数
      </Text>
      <BarChart
        h={230}
        data={monthlyOrders}
        dataKey="month"
        series={[{ name: 'orders', label: '注文件数', color: 'blue.6' }]}
        tickLine="none"
        gridAxis="y"
      />
    </Card>
  )
}
