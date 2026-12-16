import { Head } from '@inertiajs/react'
import HomeView, {
  DailyOrder,
  ExpiryAlert,
  HomeStats,
  LowStockAlert,
  MonthlyOrder,
  OverdueInboundSchedule,
  OverdueOrder,
  RecentOrder,
  StatusBreakdownItem,
} from './indexView'

// コンテナコンポーネント: props の受け渡しを担当し、描画は View に委ねる
export default function Home({
  stats,
  daily_orders,
  status_breakdown,
  monthly_orders,
  recent_orders,
  low_stock_alerts,
  low_stock_alerts_total,
  low_stock_alerts_hidden_count,
  expiry_alerts,
  expiry_alerts_total,
  expiry_alerts_hidden_count,
  overdue_orders,
  overdue_orders_total,
  overdue_orders_hidden_count,
  overdue_inbound_schedules,
  overdue_inbound_schedules_total,
  overdue_inbound_schedules_hidden_count,
}: {
  stats: HomeStats
  daily_orders: DailyOrder[]
  status_breakdown: StatusBreakdownItem[]
  monthly_orders: MonthlyOrder[]
  recent_orders: RecentOrder[]
  low_stock_alerts: LowStockAlert[]
  low_stock_alerts_total: number
  low_stock_alerts_hidden_count: number
  expiry_alerts: ExpiryAlert[]
  expiry_alerts_total: number
  expiry_alerts_hidden_count: number
  overdue_orders: OverdueOrder[]
  overdue_orders_total: number
  overdue_orders_hidden_count: number
  overdue_inbound_schedules: OverdueInboundSchedule[]
  overdue_inbound_schedules_total: number
  overdue_inbound_schedules_hidden_count: number
}) {
  return (
    <>
      <Head title="注文管理システム" />
      <HomeView
        stats={stats}
        dailyOrders={daily_orders}
        statusBreakdown={status_breakdown}
        monthlyOrders={monthly_orders}
        recentOrders={recent_orders}
        lowStockAlerts={low_stock_alerts}
        lowStockAlertsTotal={low_stock_alerts_total}
        lowStockAlertsHiddenCount={low_stock_alerts_hidden_count}
        expiryAlerts={expiry_alerts}
        expiryAlertsTotal={expiry_alerts_total}
        expiryAlertsHiddenCount={expiry_alerts_hidden_count}
        overdueOrders={overdue_orders}
        overdueOrdersTotal={overdue_orders_total}
        overdueOrdersHiddenCount={overdue_orders_hidden_count}
        overdueInboundSchedules={overdue_inbound_schedules}
        overdueInboundSchedulesTotal={overdue_inbound_schedules_total}
        overdueInboundSchedulesHiddenCount={overdue_inbound_schedules_hidden_count}
      />
    </>
  )
}
