import { Head, Link } from '@inertiajs/react'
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

type Stats = {
  products: number
  stock_quantity: number
  pending_orders: number
  allocated_orders: number
  shipped_orders: number
}

export default function Home({ stats }: { stats: Stats }) {
  const cards = [
    { label: '登録商品数', value: stats.products, suffix: '品目' },
    { label: '在庫総数', value: stats.stock_quantity, suffix: '個' },
    { label: '未出荷の注文', value: stats.pending_orders, suffix: '件' },
    { label: '引当済みの注文', value: stats.allocated_orders, suffix: '件' },
    { label: '出荷済みの注文', value: stats.shipped_orders, suffix: '件' },
  ]
  return (
    <div>
      <Head title="倉庫管理システム" />
      <div className="mb-8 overflow-hidden rounded-2xl bg-gradient-to-r from-indigo-600 via-indigo-600 to-violet-600 p-8 text-white shadow-lg shadow-indigo-200">
        <h1 className="text-3xl font-bold tracking-tight">倉庫管理システム</h1>
        <p className="mt-2 text-indigo-100">
          商品・在庫・注文・引当・伝票・検品・出庫までをひとつの流れで管理します。
        </p>
      </div>

      <div className="mb-8 grid grid-cols-2 gap-4 lg:grid-cols-5">
        {cards.map((card) => (
          <div
            key={card.label}
            className="rounded-xl border border-slate-200 bg-white p-4 shadow-sm"
          >
            <p className="text-xs font-medium tracking-wide text-slate-500">{card.label}</p>
            <p className="mt-1 text-2xl font-bold tracking-tight text-slate-900 text-slate-900">
              {card.value.toLocaleString()}
              <span className="ml-1 text-sm font-medium text-slate-400">{card.suffix}</span>
            </p>
          </div>
        ))}
      </div>

      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {MENU.map((item) => {
          const Icon = item.icon
          return (
            <Link
              key={item.href}
              href={item.href}
              className="group rounded-xl border border-slate-200 bg-white p-5 shadow-sm transition hover:-translate-y-0.5 hover:shadow-md"
            >
              <div className="mb-3 flex h-10 w-10 items-center justify-center rounded-lg bg-brand-50 text-brand-600 transition group-hover:bg-brand-600 group-hover:text-white">
                <Icon className="h-5 w-5" />
              </div>
              <div className="mb-1 flex items-center gap-1 text-base font-semibold text-slate-900">
                {item.label}
                <ArrowRight className="h-4 w-4 text-slate-300 transition group-hover:translate-x-0.5 group-hover:text-brand-600" />
              </div>
              <div className="text-sm text-slate-500">{item.description}</div>
            </Link>
          )
        })}
      </div>
    </div>
  )
}
