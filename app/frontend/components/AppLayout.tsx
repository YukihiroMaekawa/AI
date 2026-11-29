import { Link, router } from '@inertiajs/react'
import { useEffect, useState, type ReactNode } from 'react'
import { AppShell, Container, Group, NavLink, Stack, Text, ThemeIcon } from '@mantine/core'
import {
  Boxes,
  ClipboardList,
  Home,
  Layers,
  MapPin,
  Package,
  Truck,
  Warehouse,
} from 'lucide-react'

const NAV = [
  { href: '/', label: 'トップ', icon: Home },
  { href: '/products', label: '商品マスター', icon: Package },
  { href: '/locations', label: 'ロケーション', icon: MapPin },
  { href: '/shelves', label: '棚', icon: Layers },
  { href: '/stocks', label: '在庫', icon: Boxes },
  { href: '/orders', label: '注文', icon: ClipboardList },
  { href: '/shipments', label: '出庫登録', icon: Truck },
]

function isActive(pathname: string, href: string) {
  if (href === '/') return pathname === '/'
  return pathname === href || pathname.startsWith(`${href}/`)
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

  return (
    <AppShell navbar={{ width: 250, breakpoint: 'sm' }} padding="lg">
      <AppShell.Navbar p="md" style={{ background: '#020617', borderRight: 'none' }}>
        <Group gap="sm" px="xs" pt="xs" pb="xl">
          <ThemeIcon size={40} radius="md" variant="gradient" gradient={{ from: 'indigo', to: 'violet', deg: 135 }}>
            <Warehouse size={20} />
          </ThemeIcon>
          <div>
            <Text size="sm" fw={700} c="white" lh={1.2}>
              倉庫管理
            </Text>
            <Text size="xs" c="gray.5" lh={1.2}>
              Warehouse System
            </Text>
          </div>
        </Group>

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
                variant={active ? 'filled' : 'subtle'}
                color="indigo"
                leftSection={<Icon size={17} />}
                styles={{
                  root: { borderRadius: 8, color: active ? undefined : '#94a3b8' },
                  label: { fontSize: 14, fontWeight: 500 },
                }}
              />
            )
          })}
        </Stack>

        <Text size="xs" c="gray.6" px="xs" mt="auto">
          SDD Warehouse Project
        </Text>
      </AppShell.Navbar>

      <AppShell.Main>
        <Container size="xl" px={0}>
          {children}
        </Container>
      </AppShell.Main>
    </AppShell>
  )
}
