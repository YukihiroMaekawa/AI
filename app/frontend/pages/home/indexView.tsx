import { Link } from '@inertiajs/react'
import {
  Badge,
  Button,
  Card,
  Grid,
  Group,
  Paper,
  Table,
  Text,
  ThemeIcon,
  Title,
} from '@mantine/core'
import { AreaChart, BarChart, DonutChart } from '@mantine/charts'
import {
  ArrowRight,
  Boxes,
  CalendarDays,
  ClipboardList,
  Package,
  TrendingDown,
  TrendingUp,
  Truck,
} from 'lucide-react'
import { StatusBadge, statusChartColors } from '../../components/ui'
import { formatNumber } from '../../lib/format'

export type HomeStats = {
  products: number
  stock_quantity: number
  pending_orders: number
  allocated_orders: number
  shipped_orders: number
  orders_this_month: number
  orders_last_month: number
  orders_delta_percent: number | null
  total_orders: number
}

export type DailyOrder = { date: string; orders: number }
export type StatusBreakdownItem = { status: string; name: string; value: number }
export type MonthlyOrder = { month: string; orders: number }
export type RecentOrder = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  recipient_name: string
  delivery_date: string | null
  status: string
  status_label: string
}
export type LowStockAlert = {
  product_id: number
  product_label: string
  unallocated_quantity: number
  low_stock_threshold: number
}
export type OverdueOrder = {
  id: number
  order_number: string
  delivery_date: string
  days_overdue: number
  status: string
  status_label: string
}
export type OverdueInboundSchedule = {
  id: number
  schedule_number: string
  scheduled_date: string
  days_overdue: number
}

function StatCard({
  label,
  badge,
  value,
  suffix,
  sub,
  icon: Icon,
  color,
  delta,
}: {
  label: string
  badge: string
  value: number
  suffix: string
  sub: string
  icon: typeof Package
  color: string
  delta?: number | null
}) {
  return (
    <Card withBorder radius="lg" padding="lg" style={{ position: 'relative', overflow: 'hidden' }}>
      <Group justify="space-between" mb="xs">
        <Text size="xs" fw={600} c="dimmed" tt="uppercase">
          {label}
        </Text>
        <Badge variant="light" color={color} radius="sm">
          {badge}
        </Badge>
      </Group>
      <Group gap="xs" align="baseline">
        <Text size="28px" fw={700} lh={1.1}>
          {formatNumber(value)}
        </Text>
        <Text size="sm" c="dimmed">
          {suffix}
        </Text>
        {delta !== undefined && delta !== null && (
          <Group gap={2} c={delta >= 0 ? 'teal.7' : 'red.6'}>
            {delta >= 0 ? <TrendingUp size={15} /> : <TrendingDown size={15} />}
            <Text size="sm" fw={600}>
              {delta >= 0 ? '+' : ''}
              {delta}%
            </Text>
          </Group>
        )}
      </Group>
      <Text size="xs" c="dimmed" mt={4}>
        {sub}
      </Text>
      <ThemeIcon
        size={30}
        radius="md"
        variant="light"
        color={color}
        style={{ position: 'absolute', right: 16, bottom: 16, opacity: 0.9 }}
      >
        <Icon size={16} />
      </ThemeIcon>
    </Card>
  )
}

// プレゼンテーションコンポーネント: props だけで描画し、状態や通信は持たない
export default function HomeView({
  stats,
  dailyOrders,
  statusBreakdown,
  monthlyOrders,
  recentOrders,
  lowStockAlerts,
  overdueOrders,
  overdueInboundSchedules,
}: {
  stats: HomeStats
  dailyOrders: DailyOrder[]
  statusBreakdown: StatusBreakdownItem[]
  monthlyOrders: MonthlyOrder[]
  recentOrders: RecentOrder[]
  lowStockAlerts: LowStockAlert[]
  overdueOrders: OverdueOrder[]
  overdueInboundSchedules: OverdueInboundSchedule[]
}) {
  // 前月比と注文総数はサーバーが算出して渡す（フロントは表示だけ）
  const delta = stats.orders_delta_percent
  const totalOrders = stats.total_orders
  const donutData = statusBreakdown.map((item) => ({
    name: item.name,
    value: item.value,
    color: statusChartColors[item.status] || 'gray.5',
  }))
  const today = new Date().toLocaleDateString('ja-JP', { month: 'long', day: 'numeric' })

  return (
    <div>
      <Group justify="space-between" mb="lg" align="flex-end">
        <div>
          <Title order={2}>ダッシュボード</Title>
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

      <Grid mb="lg">
        <Grid.Col span={{ base: 12, sm: 6, lg: 3 }}>
          <StatCard
            label="登録商品数"
            badge="マスター"
            value={stats.products}
            suffix="品目"
            sub="商品マスターの登録数"
            icon={Package}
            color="blue"
          />
        </Grid.Col>
        <Grid.Col span={{ base: 12, sm: 6, lg: 3 }}>
          <StatCard
            label="在庫総数"
            badge="現在"
            value={stats.stock_quantity}
            suffix="個"
            sub="全ロケーションの合計"
            icon={Boxes}
            color="cyan"
          />
        </Grid.Col>
        <Grid.Col span={{ base: 12, sm: 6, lg: 3 }}>
          <StatCard
            label="今月の注文件数"
            badge="今月"
            value={stats.orders_this_month}
            suffix="件"
            sub={delta === null ? '先月のデータがありません' : '先月との比較'}
            icon={ClipboardList}
            color="violet"
            delta={delta}
          />
        </Grid.Col>
        <Grid.Col span={{ base: 12, sm: 6, lg: 3 }}>
          <StatCard
            label="出庫待ち"
            badge="引当済"
            value={stats.allocated_orders}
            suffix="件"
            sub={`未出荷は ${stats.pending_orders} 件`}
            icon={Truck}
            color="orange"
          />
        </Grid.Col>
      </Grid>

      <Card withBorder radius="lg" padding="lg" mb="lg">
        <Group justify="space-between" mb="sm">
          <Group gap="xs">
            <Text fw={600}>在庫アラート</Text>
            <Badge variant="light" color={lowStockAlerts.length > 0 ? 'red' : 'gray'} radius="sm">
              {lowStockAlerts.length} 件
            </Badge>
          </Group>
          <Button
            component={Link}
            href="/stocks"
            size="xs"
            variant="subtle"
            rightSection={<ArrowRight size={14} />}
          >
            在庫一覧を見る
          </Button>
        </Group>
        {lowStockAlerts.length === 0 ? (
          <Text c="dimmed" size="sm">
            在庫アラートはありません
          </Text>
        ) : (
          <Table highlightOnHover>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>商品</Table.Th>
                <Table.Th>未引当数（全倉庫）</Table.Th>
                <Table.Th>下限数</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {lowStockAlerts.map((alert) => (
                <Table.Tr key={alert.product_id}>
                  <Table.Td>{alert.product_label}</Table.Td>
                  <Table.Td>
                    <Text span c="red.7" fw={600}>
                      {alert.unallocated_quantity}
                    </Text>
                  </Table.Td>
                  <Table.Td>{alert.low_stock_threshold}</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        )}
      </Card>

      <Grid mb="lg">
        <Grid.Col span={{ base: 12, lg: 6 }}>
          <Card withBorder radius="lg" padding="lg" h="100%">
            <Group justify="space-between" mb="sm">
              <Group gap="xs">
                <Text fw={600}>遅延アラート（注文）</Text>
                <Badge
                  variant="light"
                  color={overdueOrders.length > 0 ? 'red' : 'gray'}
                  radius="sm"
                >
                  {overdueOrders.length} 件
                </Badge>
              </Group>
              <Button
                component={Link}
                href="/orders"
                size="xs"
                variant="subtle"
                rightSection={<ArrowRight size={14} />}
              >
                注文一覧を見る
              </Button>
            </Group>
            {overdueOrders.length === 0 ? (
              <Text c="dimmed" size="sm">
                遅延している注文はありません
              </Text>
            ) : (
              <Table highlightOnHover>
                <Table.Thead>
                  <Table.Tr>
                    <Table.Th>注文番号</Table.Th>
                    <Table.Th>配送予定日</Table.Th>
                    <Table.Th>遅延日数</Table.Th>
                    <Table.Th>ステータス</Table.Th>
                  </Table.Tr>
                </Table.Thead>
                <Table.Tbody>
                  {overdueOrders.map((order) => (
                    <Table.Tr key={order.id}>
                      <Table.Td>{order.order_number}</Table.Td>
                      <Table.Td>{order.delivery_date}</Table.Td>
                      <Table.Td>
                        <Text span c="red.7" fw={600}>
                          {order.days_overdue} 日
                        </Text>
                      </Table.Td>
                      <Table.Td>
                        <StatusBadge status={order.status} label={order.status_label} />
                      </Table.Td>
                    </Table.Tr>
                  ))}
                </Table.Tbody>
              </Table>
            )}
          </Card>
        </Grid.Col>
        <Grid.Col span={{ base: 12, lg: 6 }}>
          <Card withBorder radius="lg" padding="lg" h="100%">
            <Group justify="space-between" mb="sm">
              <Group gap="xs">
                <Text fw={600}>遅延アラート（入庫予定）</Text>
                <Badge
                  variant="light"
                  color={overdueInboundSchedules.length > 0 ? 'red' : 'gray'}
                  radius="sm"
                >
                  {overdueInboundSchedules.length} 件
                </Badge>
              </Group>
              <Button
                component={Link}
                href="/inbound_schedules"
                size="xs"
                variant="subtle"
                rightSection={<ArrowRight size={14} />}
              >
                入庫予定一覧を見る
              </Button>
            </Group>
            {overdueInboundSchedules.length === 0 ? (
              <Text c="dimmed" size="sm">
                遅延している入庫予定はありません
              </Text>
            ) : (
              <Table highlightOnHover>
                <Table.Thead>
                  <Table.Tr>
                    <Table.Th>入庫予定番号</Table.Th>
                    <Table.Th>入庫予定日</Table.Th>
                    <Table.Th>遅延日数</Table.Th>
                  </Table.Tr>
                </Table.Thead>
                <Table.Tbody>
                  {overdueInboundSchedules.map((schedule) => (
                    <Table.Tr key={schedule.id}>
                      <Table.Td>{schedule.schedule_number}</Table.Td>
                      <Table.Td>{schedule.scheduled_date}</Table.Td>
                      <Table.Td>
                        <Text span c="red.7" fw={600}>
                          {schedule.days_overdue} 日
                        </Text>
                      </Table.Td>
                    </Table.Tr>
                  ))}
                </Table.Tbody>
              </Table>
            )}
          </Card>
        </Grid.Col>
      </Grid>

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

      <Grid>
        <Grid.Col span={{ base: 12, lg: 4 }}>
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
        </Grid.Col>
        <Grid.Col span={{ base: 12, lg: 8 }}>
          <Card withBorder radius="lg" padding="lg">
            <Group justify="space-between" mb="sm">
              <Text fw={600}>直近の注文</Text>
              <Button
                component={Link}
                href="/orders"
                size="xs"
                variant="subtle"
                rightSection={<ArrowRight size={14} />}
              >
                すべて見る
              </Button>
            </Group>
            {recentOrders.length === 0 ? (
              <Text c="dimmed" size="sm">
                注文はまだありません
              </Text>
            ) : (
              <Table highlightOnHover>
                <Table.Thead>
                  <Table.Tr>
                    <Table.Th>注文番号</Table.Th>
                    <Table.Th>商品</Table.Th>
                    <Table.Th>個数</Table.Th>
                    <Table.Th>出荷先</Table.Th>
                    <Table.Th>配送予定日</Table.Th>
                    <Table.Th>ステータス</Table.Th>
                  </Table.Tr>
                </Table.Thead>
                <Table.Tbody>
                  {recentOrders.map((order) => (
                    <Table.Tr key={order.id}>
                      <Table.Td>{order.order_number}</Table.Td>
                      <Table.Td>{order.product_label}</Table.Td>
                      <Table.Td>{order.quantity}</Table.Td>
                      <Table.Td>{order.recipient_name}</Table.Td>
                      <Table.Td>{order.delivery_date}</Table.Td>
                      <Table.Td>
                        <StatusBadge status={order.status} label={order.status_label} />
                      </Table.Td>
                    </Table.Tr>
                  ))}
                </Table.Tbody>
              </Table>
            )}
          </Card>
        </Grid.Col>
      </Grid>
    </div>
  )
}
