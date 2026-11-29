import { Head, Link } from '@inertiajs/react'

const MENU = [
  { href: '/products', label: '商品マスター', description: '商品の登録・編集・検索' },
  { href: '/locations', label: 'ロケーションマスター', description: '保管エリアの管理' },
  { href: '/shelves', label: '棚マスター', description: 'ロケーション内の棚の管理' },
  { href: '/stocks', label: '在庫管理', description: '商品 × ロケーション × 棚ごとの数量' },
  { href: '/orders', label: '注文一覧', description: '注文の検索・登録・CSV取り込み' },
]

export default function Home() {
  return (
    <div className="mx-auto max-w-3xl p-6">
      <Head title="倉庫管理システム" />
      <h1 className="mb-2 text-3xl font-bold">倉庫管理システム</h1>
      <p className="mb-8 text-slate-600">メニューを選んでください</p>
      <div className="grid gap-4 sm:grid-cols-2">
        {MENU.map((item) => (
          <Link
            key={item.href}
            href={item.href}
            className="rounded border border-slate-200 p-4 transition hover:border-slate-400"
          >
            <div className="mb-1 text-lg font-semibold">{item.label}</div>
            <div className="text-sm text-slate-500">{item.description}</div>
          </Link>
        ))}
      </div>
    </div>
  )
}
