import { Grid, Group, Paper, Text } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import { CalendarDays } from 'lucide-react'
import { ExpiryAlert, ExpiryAlertCard } from './expiryAlertCard'
import { LowStockAlert, LowStockAlertCard } from './lowStockAlertCard'
import {
  DailyAndStatusCharts,
  DailyOrder,
  MonthlyOrder,
  MonthlyOrdersChart,
  StatusBreakdownItem,
} from './orderCharts'
import { OverdueAlerts, OverdueInboundSchedule, OverdueOrder } from './overdueAlerts'
import { RecentOrder, RecentOrdersCard } from './recentOrdersCard'
import { HomeStats, StatCards } from './statCards'

export type {
  DailyOrder,
  ExpiryAlert,
  HomeStats,
  LowStockAlert,
  MonthlyOrder,
  OverdueInboundSchedule,
  OverdueOrder,
  RecentOrder,
  StatusBreakdownItem,
}

// プレゼンテーションコンポーネント: セクションを組み立てるだけで、状態や通信は持たない
export default function HomeView({
  stats,
  dailyOrders,
  statusBreakdown,
  monthlyOrders,
  recentOrders,
  lowStockAlerts,
  expiryAlerts,
  expiryAlertsTotal,
  expiryAlertsHiddenCount,
  overdueOrders,
  overdueInboundSchedules,
}: {
  stats: HomeStats
  dailyOrders: DailyOrder[]
  statusBreakdown: StatusBreakdownItem[]
  monthlyOrders: MonthlyOrder[]
  recentOrders: RecentOrder[]
  lowStockAlerts: LowStockAlert[]
  expiryAlerts: ExpiryAlert[]
  expiryAlertsTotal: number
  expiryAlertsHiddenCount: number
  overdueOrders: OverdueOrder[]
  overdueInboundSchedules: OverdueInboundSchedule[]
}) {
  const today = new Date().toLocaleDateString('ja-JP', { month: 'long', day: 'numeric' })

  return (
    <div>
      <Group justify="space-between" mb="lg" align="flex-end">
        <div>
          <PageTitle>ダッシュボード</PageTitle>
          <Text c="dimmed" size="sm" mt={2}>
            在庫と注文の状況を確認できます
          </Text>
        </div>
        <Paper withBorder radius="xl" px="md" py={6}>
          <Group gap={6}>
            <CalendarDays size={15} className="text-slate-400" />
            <Text size="sm" fw={500}>
              今日: {today}
            </Text>
          </Group>
        </Paper>
      </Group>

      <StatCards stats={stats} />

      <LowStockAlertCard lowStockAlerts={lowStockAlerts} />

      <ExpiryAlertCard
        expiryAlerts={expiryAlerts}
        expiryAlertsTotal={expiryAlertsTotal}
        expiryAlertsHiddenCount={expiryAlertsHiddenCount}
      />

      <OverdueAlerts
        overdueOrders={overdueOrders}
        overdueInboundSchedules={overdueInboundSchedules}
      />

      <DailyAndStatusCharts
        dailyOrders={dailyOrders}
        statusBreakdown={statusBreakdown}
        totalOrders={stats.total_orders}
      />

      <Grid>
        <Grid.Col span={{ base: 12, lg: 4 }}>
          <MonthlyOrdersChart monthlyOrders={monthlyOrders} />
        </Grid.Col>
        <Grid.Col span={{ base: 12, lg: 8 }}>
          <RecentOrdersCard recentOrders={recentOrders} />
        </Grid.Col>
      </Grid>
    </div>
  )
}
