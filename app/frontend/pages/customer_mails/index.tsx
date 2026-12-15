import { Head, router, useForm } from '@inertiajs/react'
import { useState } from 'react'
import CustomerMailsIndexView, { CampaignSummary, Candidate, SegmentConditions } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useBulkSelection } from '../../lib/useBulkSelection'

// コンテナコンポーネント: 状態と通信（セグメント検索・選択・送信）を担当し、
// 描画は View に委ねる。候補の初期選択は送信可能な顧客すべて。
export default function CustomerMailsIndex({
  candidates,
  candidates_total,
  candidates_hidden_count,
  conditions,
  expiring_soon_days,
  max_rank,
  campaigns,
}: {
  candidates: Candidate[]
  candidates_total: number
  candidates_hidden_count: number
  conditions: SegmentConditions
  expiring_soon_days: number
  max_rank: number
  campaigns: CampaignSummary[]
}) {
  const [form, setForm] = useState<SegmentConditions>(conditions)
  const { selectedIds, toggle, toggleAll, allSelected } = useBulkSelection(
    candidates,
    (candidate) => candidate.mailable,
    candidates.filter((candidate) => candidate.mailable).map((candidate) => candidate.id),
  )
  const mail = useForm({ subject: '', body: '' })

  const search = () => {
    router.get('/customer_mails', { ...form }, { preserveState: false })
  }

  const send = () => {
    confirmAction(`選択した${selectedIds.length}件の顧客へメールを送信しますか？`, () => {
      mail.transform((data) => ({
        ...data,
        customer_ids: selectedIds,
        min_point_balance: form.min_point_balance,
        has_expiring_points: form.has_expiring_points,
        min_orders_count: form.min_orders_count,
        min_rank: form.min_rank,
        last_order_before_days: form.last_order_before_days,
        include_never_ordered: form.include_never_ordered,
      }))
      mail.post('/customer_mails')
    })
  }

  return (
    <>
      <Head title="メール通知" />
      <CustomerMailsIndexView
        candidates={candidates}
        candidatesTotal={candidates_total}
        candidatesHiddenCount={candidates_hidden_count}
        expiringSoonDays={expiring_soon_days}
        maxRank={max_rank}
        campaigns={campaigns}
        form={form}
        selectedIds={selectedIds}
        allSelected={allSelected}
        subject={mail.data.subject}
        body={mail.data.body}
        errors={mail.errors}
        processing={mail.processing}
        onFormChange={setForm}
        onSearch={search}
        onToggle={toggle}
        onToggleAll={toggleAll}
        onSubjectChange={(value) => mail.setData('subject', value)}
        onBodyChange={(value) => mail.setData('body', value)}
        onSend={send}
      />
    </>
  )
}
