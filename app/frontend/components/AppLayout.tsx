import { Link, router } from '@inertiajs/react'
import { useEffect, useState, type ReactNode } from 'react'
import {
  ActionIcon,
  AppShell,
  Container,
  Group,
  NavLink,
  Stack,
  Text,
  ThemeIcon,
  useComputedColorScheme,
  useMantineColorScheme,
} from '@mantine/core'
import {
  Boxes,
  ClipboardList,
  Home,
  Layers,
  MapPin,
  Moon,
  Package,
  Sun,
  Truck,
  Warehouse,
} from 'lucide-react'

const NAV = [
  { href: '/', label: 'トップ', title: 'ダッシュボード', icon: Home },
  { href: '/products', label: '商品マスター', title: '商品マスター', icon: Package },
  { href: '/locations', label: 'ロケーション', title: 'ロケーションマスター', icon: MapPin },
  { href: '/shelves', label: '棚', title: '棚マスター', icon: Layers },
  { href: '/stocks', label: '在庫', title: '在庫管理', icon: Boxes },
  { href: '/orders', label: '注文', title: '注文管理', icon: ClipboardList },
  { href: '/shipments', label: '出庫登録', title: '出庫登録', icon: Truck },
]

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

export default function AppLayout({ children }: { children: ReactNode }) {
  const [pathname, setPathname] = useState(() =>
    typeof window === 'undefined' ? '/' : window.location.pathname,
  )

  useEffect(() => {
    const remove = router.on('navigate', (event) => {
      setPathname(new URL(event.detail.page.url, window.location.origin).pathname)
    })
    return () => remove()
  }, [])

  const current = [...NAV].reverse().find((item) => isActive(pathname, item.href))
  const today = new Date().toLocaleDateString('ja-JP', {
    year: 'numeric',
    month: 'long',
    day: 'numeric',
    weekday: 'short',
  })

  return (
    <AppShell
      header={{ height: 60 }}
      navbar={{ width: 264, breakpoint: 'sm' }}
      padding="lg"
    >
      <AppShell.Header>
        <Group justify="space-between" h="100%" px="lg">
          <Text fw={700} size="lg">
            {current?.title ?? '倉庫管理システム'}
          </Text>
          <Group gap="md">
            <Text size="sm" c="dimmed" visibleFrom="sm">
              {today}
            </Text>
            <ColorSchemeToggle />
          </Group>
        </Group>
      </AppShell.Header>

      <AppShell.Navbar p="md">
        <Group gap="sm" px="xs" pt="xs" pb="lg">
          <ThemeIcon size={40} radius="lg" variant="gradient" gradient={{ from: 'indigo', to: 'violet', deg: 135 }}>
            <Warehouse size={20} />
          </ThemeIcon>
          <div>
            <Text size="sm" fw={700} lh={1.2}>
              倉庫管理
            </Text>
            <Text size="xs" c="dimmed" lh={1.2}>
              Warehouse System
            </Text>
          </div>
        </Group>

        <Text size="xs" fw={600} c="dimmed" px="xs" mb="xs" tt="uppercase">
          メニュー
        </Text>
        <Stack gap={4}>
          {NAV.map((item) => {
            const Icon = item.icon
            const active = isActive(pathname, item.href)
            return (
              <NavLink
                key={item.href}
                component={Link}
                href={item.href}
                label={item.label}
                active={active}
                variant={active ? 'light' : 'subtle'}
                color="indigo"
                leftSection={<Icon size={17} />}
                styles={{
                  root: { borderRadius: 10 },
                  label: { fontSize: 14, fontWeight: active ? 600 : 500 },
                }}
              />
            )
          })}
        </Stack>

        <Text size="xs" c="dimmed" px="xs" mt="auto">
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
