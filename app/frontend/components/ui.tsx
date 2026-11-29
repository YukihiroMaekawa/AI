import type { ReactNode } from 'react'

// 共通UIコンポーネント（デザイン刷新で導入）

export const btnPrimary =
  'inline-flex items-center gap-1.5 rounded-lg bg-brand-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-brand-500 focus:outline-none focus-visible:ring-2 focus-visible:ring-brand-500 disabled:opacity-40'
export const btnSecondary =
  'inline-flex items-center gap-1.5 rounded-lg bg-white px-4 py-2 text-sm font-medium text-slate-700 shadow-sm ring-1 ring-slate-300 transition hover:bg-slate-50 disabled:opacity-40'
export const btnDanger =
  'inline-flex items-center gap-1.5 rounded-lg bg-rose-600 px-4 py-2 text-sm font-medium text-white shadow-sm transition hover:bg-rose-500 disabled:opacity-40'
export const linkAction =
  'mr-3 inline-flex items-center gap-1 text-sm font-medium text-brand-600 hover:text-brand-500'
export const inputClass =
  'w-full rounded-lg border-slate-300 shadow-sm focus:border-brand-500 focus:ring-brand-500'
export const labelClass = 'mb-1 block text-sm font-medium text-slate-700'

export function Card({ children, className = '' }: { children: ReactNode; className?: string }) {
  return (
    <div className={`rounded-xl border border-slate-200 bg-white shadow-sm ${className}`}>
      {children}
    </div>
  )
}

export function PageHeader({
  title,
  description,
  action,
}: {
  title: string
  description?: string
  action?: ReactNode
}) {
  return (
    <div className="mb-6 flex flex-wrap items-end justify-between gap-3">
      <div>
        <h1 className="text-2xl font-bold tracking-tight text-slate-900">{title}</h1>
        {description && <p className="mt-1 text-sm text-slate-500">{description}</p>}
      </div>
      {action}
    </div>
  )
}

const badgeColors: Record<string, string> = {
  pending: 'bg-amber-100 text-amber-800 ring-amber-200',
  allocated: 'bg-sky-100 text-sky-800 ring-sky-200',
  shipped: 'bg-emerald-100 text-emerald-800 ring-emerald-200',
  cancelled: 'bg-slate-200 text-slate-600 ring-slate-300',
}

export function StatusBadge({ status, label }: { status: string; label: string }) {
  const color = badgeColors[status] || 'bg-slate-100 text-slate-700 ring-slate-200'
  return (
    <span
      className={`inline-flex items-center rounded-full px-2.5 py-0.5 text-xs font-semibold ring-1 ring-inset ${color}`}
    >
      {label}
    </span>
  )
}
