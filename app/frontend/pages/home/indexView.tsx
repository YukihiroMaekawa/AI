import { Link } from '@inertiajs/react'
import { Card, Group, SimpleGrid, Text, ThemeIcon, Title } from '@mantine/core'
import {
  ArrowRight,
  Boxes,
  ClipboardList,
  Layers,
  MapPin,
  Package,
  Truck,
} from 'lucide-react'

const MENU = [
  { href: '/products', label: '商品マスター', description: '商品の登録・編集・検索', icon: Package },
  { href: '/locations', label: 'ロケーションマスター', description: '保管エリアの管理', icon: MapPin },
  { href: '/shelves', label: '棚マスター', description: 'ロケーション内の棚の管理', icon: Layers },
  { href: '/stocks', label: '在庫管理', description: '商品 × ロケーション × 棚ごとの数量', icon: Boxes },
  { href: '/orders', label: '注文一覧', description: '注文の検索・登録・CSV取り込み', icon: ClipboardList },
  { href: '/shipments', label: '出庫登録', description: '検品済み注文の出庫と在庫の減算', icon: Truck },
]

export type HomeStats = {
  products: number
  stock_quantity: number
  pending_orders: number
  allocated_orders: number
  shipped_orders: number
}

// プレゼンテーションコンポーネント: props だけで描画し、状態や通信は持たない
export default function HomeView({ stats }: { stats: HomeStats }) {
  const cards = [
    { label: '登録商品数', value: stats.products, suffix: '品目' },
    { label: '在庫総数', value: stats.stock_quantity, suffix: '個' },
    { label: '未出荷の注文', value: stats.pending_orders, suffix: '件' },
    { label: '引当済みの注文', value: stats.allocated_orders, suffix: '件' },
    { label: '出荷済みの注文', value: stats.shipped_orders, suffix: '件' },
  ]
  return (
    <div>
      <Card
        radius="lg"
        mb="lg"
        padding="xl"
        style={{
          background: 'linear-gradient(135deg, var(--mantine-color-indigo-6), var(--mantine-color-violet-6))',
          color: 'white',
        }}
      >
        <Title order={1} c="white">
          倉庫管理システム
        </Title>
        <Text c="indigo.1" mt="xs">
          商品・在庫・注文・引当・伝票・検品・出庫までをひとつの流れで管理します。
        </Text>
      </Card>

      <SimpleGrid cols={{ base: 2, lg: 5 }} mb="lg">
        {cards.map((card) => (
          <Card key={card.label} withBorder radius="md" padding="md">
            <Text size="xs" c="dimmed" fw={500}>
              {card.label}
            </Text>
            <Text size="xl" fw={700} mt={4}>
              {card.value.toLocaleString()}
              <Text span size="sm" c="dimmed" fw={500} ml={4}>
                {card.suffix}
              </Text>
            </Text>
          </Card>
        ))}
      </SimpleGrid>

      <SimpleGrid cols={{ base: 1, sm: 2, lg: 3 }}>
        {MENU.map((item) => {
          const Icon = item.icon
          return (
            <Card
              key={item.href}
              component={Link}
              href={item.href}
              withBorder
              radius="md"
              padding="lg"
              className="transition hover:shadow-md"
            >
              <ThemeIcon size={40} radius="md" variant="light" color="indigo" mb="sm">
                <Icon size={20} />
              </ThemeIcon>
              <Group gap={4}>
                <Text fw={600}>{item.label}</Text>
                <ArrowRight size={16} className="text-slate-400" />
              </Group>
              <Text size="sm" c="dimmed" mt={2}>
                {item.description}
              </Text>
            </Card>
          )
        })}
      </SimpleGrid>
    </div>
  )
}
