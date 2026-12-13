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
  expiry_alerts,
  expiry_alerts_total,
  expiry_alerts_hidden_count,
  overdue_orders,
  overdue_inbound_schedules,
}: {
  stats: HomeStats
  daily_orders: DailyOrder[]
  status_breakdown: StatusBreakdownItem[]
  monthly_orders: MonthlyOrder[]
  recent_orders: RecentOrder[]
  low_stock_alerts: LowStockAlert[]
  expiry_alerts: ExpiryAlert[]
  expiry_alerts_total: number
  expiry_alerts_hidden_count: number
  overdue_orders: OverdueOrder[]
  overdue_inbound_schedules: OverdueInboundSchedule[]
}) {
  return (
    <>
      <Head title="倉庫管理システム" />
      <HomeView
        stats={stats}
        dailyOrders={daily_orders}
        statusBreakdown={status_breakdown}
        monthlyOrders={monthly_orders}
        recentOrders={recent_orders}
        lowStockAlerts={low_stock_alerts}
        expiryAlerts={expiry_alerts}
        expiryAlertsTotal={expiry_alerts_total}
        expiryAlertsHiddenCount={expiry_alerts_hidden_count}
        overdueOrders={overdue_orders}
        overdueInboundSchedules={overdue_inbound_schedules}
      />
    </>
  )
}
