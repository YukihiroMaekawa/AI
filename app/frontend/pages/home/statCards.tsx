import { Badge, Card, Grid, Group, Text, ThemeIcon } from '@mantine/core'
import { Boxes, ClipboardList, Package, TrendingDown, TrendingUp, Truck } from 'lucide-react'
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

// 統計カード群: 前月比はサーバーが算出して渡す（フロントは表示だけ）
export function StatCards({ stats }: { stats: HomeStats }) {
  const delta = stats.orders_delta_percent

  return (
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
  )
}
