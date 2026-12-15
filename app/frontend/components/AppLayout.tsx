import { Link, router } from '@inertiajs/react'
import { useEffect, useState, type ReactNode } from 'react'
import {
  ActionIcon,
  AppShell,
  Burger,
  Button,
  Container,
  Group,
  Text,
  TextInput,
  useComputedColorScheme,
  useMantineColorScheme,
} from '@mantine/core'
import { LogOut, Moon, Search, Sun } from 'lucide-react'
import AppSidebarView, { isActivePath } from './AppSidebarView'
import FlashMessagesView from './FlashMessagesView'
import type { AuthProps, FlashData } from '../types'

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

export default function AppLayout({
  children,
  initialAuth,
  initialFlash,
}: {
  children: ReactNode
  initialAuth?: AuthProps
  initialFlash?: FlashData
}) {
  // AppLayout は Inertia コンポーネントの外側にあるため usePage は使えない。
  // 初期表示は entrypoint から受け取り、画面遷移のたびに共有 props で更新する
  const [auth, setAuth] = useState<AuthProps>(initialAuth ?? null)
  // redirect の notice / alert。遷移のたびに page.flash で置き換えるので、
  // 次の画面へ移動すれば消える。閉じるボタンでも消せる
  const [flash, setFlash] = useState<FlashData>(initialFlash ?? {})
  const [mobileNavOpened, setMobileNavOpened] = useState(false)
  const [pathname, setPathname] = useState(() =>
    typeof window === 'undefined' ? '/' : window.location.pathname,
  )

  useEffect(() => {
    const update = (page: { url: string; props: object; flash?: FlashData }) => {
      setPathname(new URL(page.url, window.location.origin).pathname)
      setAuth((page.props as { auth?: AuthProps }).auth ?? null)
      setFlash(page.flash ?? {})
      setMobileNavOpened(false)
    }
    // 同じURLへの redirect（プロフィールの名前変更など）では navigate が
    // 発火しないため、success でも同じ更新を行う（両方発火しても冪等）
    const removeNavigate = router.on('navigate', (event) => update(event.detail.page))
    const removeSuccess = router.on('success', (event) => update(event.detail.page))
    return () => {
      removeNavigate()
      removeSuccess()
    }
  }, [])

  const closeFlash = (key: keyof FlashData) =>
    setFlash((current) => ({ ...current, [key]: undefined }))

  // 未ログイン時（ログイン画面）はサイドバーなしで表示する
  if (!auth) {
    return (
      <Container size="sm" px="md" py="xl">
        <FlashMessagesView flash={flash} onClose={closeFlash} />
        {children}
      </Container>
    )
  }

  // メニューはサーバー（ScreenCatalog）が組み立てたものをそのまま描画する
  const items = auth.menu.flatMap((group) => group.items)
  const current = [...items].reverse().find((item) => isActivePath(pathname, item.href))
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
              {pathname === '/profile' ? 'プロフィール' : (current?.title ?? '倉庫管理システム')}
            </Text>
          </Group>
          <Group gap="md">
            {items.some((item) => item.screen === 'products') && <HeaderSearch />}
            <Text size="sm" c="dimmed" visibleFrom="md">
              {today}
            </Text>
            {/* ユーザー名から本人のプロフィール画面を開く */}
            <Text component={Link} href="/profile" size="sm" td="none" c="inherit">
              {auth.user.name}（{auth.user.role_name}）
            </Text>
            <Button
              variant="subtle"
              color="gray"
              size="sm"
              leftSection={<LogOut size={15} />}
              onClick={() => router.delete('/logout')}
            >
              ログアウト
            </Button>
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
        <AppSidebarView
          menu={auth.menu}
          pathname={pathname}
          onNavigate={() => setMobileNavOpened(false)}
        />
      </AppShell.Navbar>

      <AppShell.Main
        style={{
          background: 'light-dark(var(--mantine-color-gray-0), var(--mantine-color-dark-8))',
        }}
      >
        <Container size="xl" px={0}>
          <FlashMessagesView flash={flash} onClose={closeFlash} />
          {children}
        </Container>
      </AppShell.Main>
    </AppShell>
  )
}
