import { Link, router } from '@inertiajs/react'
import { useEffect, useState, type ReactNode } from 'react'
import {
  ActionIcon,
  AppShell,
  Burger,
  Container,
  Group,
  NavLink,
  Stack,
  Text,
  TextInput,
  ThemeIcon,
  useComputedColorScheme,
  useMantineColorScheme,
} from '@mantine/core'
import {
  ArrowLeftRight,
  BarChart3,
  Boxes,
  CalendarClock,
  ClipboardList,
  Factory,
  History,
  Home,
  Hourglass,
  JapaneseYen,
  Layers,
  Link2,
  Mail,
  MapPin,
  MessagesSquare,
  Moon,
  Package,
  PackageOpen,
  PackagePlus,
  Printer,
  RotateCcw,
  ScrollText,
  ShoppingCart,
  Sparkles,
  Ticket,
  Trash2,
  Undo2,
  Users,
  Search,
  Sun,
  TriangleAlert,
  Truck,
  Warehouse,
  Webhook,
} from 'lucide-react'

const NAV_GROUPS = [
  {
    label: '概要',
    items: [{ href: '/', label: 'トップ', title: 'ダッシュボード', icon: Home }],
  },
  {
    label: 'マスター',
    items: [
      { href: '/warehouses', label: '倉庫マスター', title: '倉庫マスター', icon: Warehouse },
      { href: '/suppliers', label: '仕入先マスター', title: '仕入先マスター', icon: Factory },
      { href: '/customers', label: '顧客マスター', title: '顧客マスター', icon: Users },
      { href: '/products', label: '商品マスター', title: '商品マスター', icon: Package },
      { href: '/coupons', label: 'クーポン', title: 'クーポン', icon: Ticket },
      { href: '/locations', label: 'ロケーション', title: 'ロケーションマスター', icon: MapPin },
      { href: '/shelves', label: '棚', title: '棚マスター', icon: Layers },
      { href: '/disposal_reasons', label: '廃棄理由', title: '廃棄理由マスター', icon: Trash2 },
      { href: '/return_reasons', label: '返品理由', title: '返品理由マスター', icon: Undo2 },
    ],
  },
  {
    label: '業務',
    items: [
      { href: '/stocks', label: '在庫', title: '在庫管理', icon: Boxes },
      { href: '/stock_transfers/new', label: '在庫移動', title: '在庫移動', icon: ArrowLeftRight },
      { href: '/purchase_orders', label: '発注', title: '発注管理', icon: ShoppingCart },
      { href: '/inbound_schedules', label: '入庫予定', title: '入庫予定管理', icon: PackagePlus },
      { href: '/orders', label: '注文', title: '注文管理', icon: ClipboardList },
      { href: '/allocations', label: '在庫引当', title: '在庫引当', icon: Link2 },
      { href: '/packings', label: '箱割り', title: '箱割り', icon: PackageOpen },
      { href: '/slip_exports', label: '伝票出力', title: '伝票出力', icon: Printer },
      { href: '/shipments', label: '出庫登録', title: '出庫登録', icon: Truck },
      { href: '/shipment_returns', label: '返品履歴', title: '返品履歴', icon: RotateCcw },
      { href: '/inquiries', label: '問い合わせ', title: '問い合わせ管理', icon: MessagesSquare },
      { href: '/customer_mails', label: 'メール通知', title: 'メール通知', icon: Mail },
      {
        href: '/stock_days_report',
        label: '在庫日数レポート',
        title: '在庫日数レポート',
        icon: CalendarClock,
      },
      {
        href: '/stagnant_stock_report',
        label: '滞留在庫レポート',
        title: '滞留在庫レポート',
        icon: Hourglass,
      },
      {
        href: '/abc_report',
        label: 'ABC分析',
        title: 'ABC分析',
        icon: BarChart3,
      },
      {
        href: '/sales_report',
        label: '売上管理',
        title: '売上管理',
        icon: JapaneseYen,
      },
      {
        href: '/shortage_simulations',
        label: '欠品シミュレーション',
        title: '欠品シミュレーション',
        icon: TriangleAlert,
      },
      { href: '/batch_runs', label: 'バッチ管理', title: 'バッチ管理', icon: History },
    ],
  },
  {
    label: 'システム',
    items: [
      { href: '/ai_assistant', label: 'AIアシスタント', title: 'AIアシスタント', icon: Sparkles },
      { href: '/webhooks', label: 'Webhook', title: 'Webhook管理', icon: Webhook },
      { href: '/audit_logs', label: '監査ログ', title: '監査ログ', icon: ScrollText },
    ],
  },
]

const ALL_ITEMS = NAV_GROUPS.flatMap((group) => group.items)

function isActive(pathname: string, href: string) {
  if (href === '/') return pathname === '/'
  return pathname === href || pathname.startsWith(`${href}/`)
}

function ColorSchemeToggle() {
  const { setColorScheme } = useMantineColorScheme()
  const computed = useComputedColorScheme('light', { getInitialValueInEffect: true })
  const dark = computed === 'dark'
  return (
    <ActionIcon
      variant="default"
      size="lg"
      radius="md"
      aria-label="ダークモード切り替え"
      onClick={() => setColorScheme(dark ? 'light' : 'dark')}
    >
      {dark ? <Sun size={17} /> : <Moon size={17} />}
    </ActionIcon>
  )
}

function HeaderSearch() {
  const [query, setQuery] = useState('')
  return (
    <form
      onSubmit={(e) => {
        e.preventDefault()
        router.get('/products', { name: query }, { preserveState: false })
      }}
    >
      <TextInput
        placeholder="商品名で検索"
        leftSection={<Search size={15} />}
        value={query}
        onChange={(e) => setQuery(e.target.value)}
        w={260}
        visibleFrom="sm"
      />
    </form>
  )
}

export default function AppLayout({ children }: { children: ReactNode }) {
  const [mobileNavOpened, setMobileNavOpened] = useState(false)
  const [pathname, setPathname] = useState(() =>
    typeof window === 'undefined' ? '/' : window.location.pathname,
  )

  useEffect(() => {
    const remove = router.on('navigate', (event) => {
      setPathname(new URL(event.detail.page.url, window.location.origin).pathname)
      setMobileNavOpened(false)
    })
    return () => remove()
  }, [])

  const current = [...ALL_ITEMS].reverse().find((item) => isActive(pathname, item.href))
  const today = new Date().toLocaleDateString('ja-JP', {
    year: 'numeric',
    month: 'long',
    day: 'numeric',
    weekday: 'short',
  })

  return (
    <AppShell
      header={{ height: 60 }}
      navbar={{
        width: 264,
        breakpoint: 'sm',
        collapsed: { mobile: !mobileNavOpened },
      }}
      padding="lg"
    >
      <AppShell.Header>
        <Group justify="space-between" h="100%" px="lg" wrap="nowrap">
          <Group gap="sm" wrap="nowrap">
            <Burger
              opened={mobileNavOpened}
              onClick={() => setMobileNavOpened((opened) => !opened)}
              hiddenFrom="sm"
              size="sm"
              aria-label="ナビゲーションを開閉"
            />
            <Text fw={700} size="lg">
              {current?.title ?? '倉庫管理システム'}
            </Text>
          </Group>
          <Group gap="md">
            <HeaderSearch />
            <Text size="sm" c="dimmed" visibleFrom="md">
              {today}
            </Text>
            <ColorSchemeToggle />
          </Group>
        </Group>
      </AppShell.Header>

      <AppShell.Navbar
        p="md"
        className="sidebar-nav"
        style={{
          background: 'light-dark(var(--mantine-color-blue-7), var(--mantine-color-blue-9))',
          borderRight: 'none',
        }}
      >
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
              倉庫管理
            </Text>
            <Text size="xs" lh={1.2} style={{ color: 'rgba(255,255,255,0.65)' }}>
              Warehouse System
            </Text>
          </div>
        </Group>

        {NAV_GROUPS.map((group) => (
          <div key={group.label} style={{ marginBottom: 18 }}>
            <Text
              size="xs"
              fw={600}
              px="xs"
              mb="xs"
              tt="uppercase"
              style={{ color: 'rgba(255,255,255,0.55)', letterSpacing: 1 }}
            >
              {group.label}
            </Text>
            <Stack gap={4}>
              {group.items.map((item) => {
                const Icon = item.icon
                const active = isActive(pathname, item.href)
                return (
                  <NavLink
                    key={item.href}
                    component={Link}
                    href={item.href}
                    label={item.label}
                    active={active}
                    onClick={() => setMobileNavOpened(false)}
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
          SDD Warehouse Project
        </Text>
      </AppShell.Navbar>

      <AppShell.Main
        style={{
          background: 'light-dark(var(--mantine-color-gray-0), var(--mantine-color-dark-8))',
        }}
      >
        <Container size="xl" px={0}>
          {children}
        </Container>
      </AppShell.Main>
    </AppShell>
  )
}
