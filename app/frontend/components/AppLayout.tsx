import { Link, router } from '@inertiajs/react'
import { useEffect, useState, type ReactNode } from 'react'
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
    <div className="min-h-screen">
      {/* サイドバー */}
      <aside className="fixed inset-y-0 left-0 z-20 flex w-60 flex-col bg-slate-950 text-slate-300">
        <div className="flex items-center gap-3 px-5 pt-6 pb-8">
          <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-gradient-to-br from-indigo-500 to-violet-600 text-white shadow-lg shadow-indigo-950/50">
            <Warehouse className="h-5 w-5" />
          </div>
          <div>
            <p className="text-sm font-bold tracking-tight text-white">倉庫管理</p>
            <p className="text-xs text-slate-400">Warehouse System</p>
          </div>
        </div>
        <nav className="flex-1 space-y-1 px-3">
          {NAV.map((item) => {
            const active = isActive(pathname, item.href)
            const Icon = item.icon
            return (
              <Link
                key={item.href}
                href={item.href}
                className={`flex items-center gap-3 rounded-lg px-3 py-2 text-sm font-medium transition ${
                  active
                    ? 'bg-white/10 text-white shadow-inner'
                    : 'text-slate-400 hover:bg-white/5 hover:text-white'
                }`}
              >
                <Icon className={`h-4.5 w-4.5 ${active ? 'text-indigo-300' : ''}`} />
                {item.label}
                {active && <span className="ml-auto h-1.5 w-1.5 rounded-full bg-indigo-400" />}
              </Link>
            )
          })}
        </nav>
        <p className="px-5 pb-5 text-xs text-slate-500">SDD Warehouse Project</p>
      </aside>

      {/* コンテンツ */}
      <main className="pl-60">
        <div className="mx-auto max-w-6xl px-8 py-8">{children}</div>
      </main>
    </div>
  )
}
