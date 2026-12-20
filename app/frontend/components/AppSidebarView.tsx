import { Link } from '@inertiajs/react'
import { Group, NavLink, Stack, Text, ThemeIcon } from '@mantine/core'
import {
  ArrowLeftRight,
  BarChart3,
  Boxes,
  CalendarClock,
  Clock3,
  ClipboardList,
  ClipboardCheck,
  Coins,
  Database,
  ChartNoAxesCombined,
  Factory,
  History,
  Home,
  Hourglass,
  JapaneseYen,
  KeyRound,
  Layers,
  Link2,
  Mail,
  MapPin,
  MessagesSquare,
  Newspaper,
  Package,
  PackageOpen,
  PackagePlus,
  HandCoins,
  Printer,
  ReceiptText,
  RotateCcw,
  Search,
  ScrollText,
  ShoppingCart,
  Sparkles,
  Ticket,
  Trash2,
  Undo2,
  UserCog,
  Users,
  TriangleAlert,
  Truck,
  Tablet,
  Warehouse,
  Webhook,
  type LucideIcon,
} from 'lucide-react'
import type { MenuGroup } from '../types'

// 画面キーとアイコンの対応だけをフロントに置く。
// メニュー構成（グループ・表示名・見出し・入口パス）の正は
// サーバーの ScreenCatalog で、アクセスできる画面だけが props で届く。
const SCREEN_ICONS: Record<string, LucideIcon> = {
  dashboard: Home,
  warehouses: Warehouse,
  areas: MapPin,
  trucks: Truck,
  truck_tracking: MapPin,
  truck_mileages: Truck,
  driver_work_reports: Clock3,
  vehicle_terminals: Tablet,
  drivers: Users,
  vehicle_inspection_items: ClipboardCheck,
  admin_message_templates: ScrollText,
  driver_message_templates: ScrollText,
  suppliers: Factory,
  customers: Users,
  artists: Users,
  venues: MapPin,
  product_plans: Package,
  products: Package,
  packing_insert_settings: PackagePlus,
  coupons: Ticket,
  locations: MapPin,
  shelves: Layers,
  disposal_reasons: Trash2,
  return_reasons: Undo2,
  stocks: Boxes,
  stock_transfers: ArrowLeftRight,
  stock_placement_suggestions: Sparkles,
  stock_movements: History,
  stocktakings: ClipboardList,
  purchase_orders: ShoppingCart,
  inbound_schedules: PackagePlus,
  orders: ClipboardList,
  ticket_check_ins: Ticket,
  payment_receipts: HandCoins,
  allocations: Link2,
  packings: PackageOpen,
  slip_exports: Printer,
  shipments: Truck,
  shipment_returns: RotateCcw,
  inquiries: MessagesSquare,
  truck_messages: MessagesSquare,
  customer_mails: Mail,
  stock_days_reports: CalendarClock,
  stagnant_stock_reports: Hourglass,
  abc_reports: BarChart3,
  sales_reports: JapaneseYen,
  demand_forecast_reports: ChartNoAxesCombined,
  truck_fleet_forecasts: ChartNoAxesCombined,
  purchase_order_suggestions: ShoppingCart,
  shipment_reports: Truck,
  supplier_payment_notices: ReceiptText,
  point_reports: Coins,
  point_adjustment_requests: Coins,
  inquiry_reports: BarChart3,
  return_reason_reports: RotateCcw,
  shortage_simulations: TriangleAlert,
  batch_runs: History,
  ai_assistant: Sparkles,
  ai_weekly_reports: Newspaper,
  ai_agent_requests: Sparkles,
  webhooks: Webhook,
  audit_logs: ScrollText,
  audit_logs_dynamodb: Database,
  audit_logs_elasticsearch: Search,
  users: UserCog,
  roles: KeyRound,
}

export function isActivePath(pathname: string, href: string) {
  if (href === '/') return pathname === '/'
  if (href === '/audit_logs') return pathname === href
  return pathname === href || pathname.startsWith(`${href}/`)
}

// プレゼンテーションコンポーネント: サイドバーの描画だけを担当する
export default function AppSidebarView({
  menu,
  pathname,
  onNavigate,
}: {
  menu: MenuGroup[]
  pathname: string
  onNavigate: () => void
}) {
  return (
    <>
      <Group gap="sm" px="xs" pt="xs" pb="lg">
        <ThemeIcon
          size={40}
          radius="lg"
          variant="filled"
          color="blue.4"
          style={{ background: 'rgba(255,255,255,0.18)', color: '#fff' }}
        >
          <Warehouse size={20} />
        </ThemeIcon>
        <div>
          <Text size="sm" fw={700} lh={1.2} c="white">
            注文管理
          </Text>
          <Text size="xs" lh={1.2} style={{ color: 'rgba(255,255,255,0.65)' }}>
            Order Management System
          </Text>
        </div>
      </Group>

      {menu.map((group) => (
        <div key={group.group} style={{ marginBottom: 18 }}>
          <Text
            size="xs"
            fw={600}
            px="xs"
            mb="xs"
            tt="uppercase"
            style={{ color: 'rgba(255,255,255,0.55)', letterSpacing: 1 }}
          >
            {group.group}
          </Text>
          <Stack gap={4}>
            {group.items.map((item) => {
              const Icon = SCREEN_ICONS[item.screen] ?? Package
              const active = isActivePath(pathname, item.href)
              return (
                <NavLink
                  key={item.href}
                  component={Link}
                  href={item.href}
                  label={item.label}
                  active={active}
                  onClick={onNavigate}
                  variant="subtle"
                  leftSection={<Icon size={17} />}
                  styles={{
                    root: {
                      borderRadius: 10,
                      color: '#fff',
                      backgroundColor: active ? 'rgba(255,255,255,0.18)' : undefined,
                    },
                    label: { fontSize: 14, fontWeight: active ? 600 : 500 },
                    section: { color: 'rgba(255,255,255,0.85)' },
                  }}
                />
              )
            })}
          </Stack>
        </div>
      ))}

      <Text size="xs" px="xs" mt="auto" style={{ color: 'rgba(255,255,255,0.5)' }}>
        SDD Order Management Project
      </Text>
    </>
  )
}
