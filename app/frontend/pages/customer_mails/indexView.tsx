import PageTitle from '../../components/PageTitle'
import CampaignHistorySectionView from './index/CampaignHistorySectionView'
import MailContentSectionView from './index/MailContentSectionView'
import SegmentSectionView from './index/SegmentSectionView'
import type { CampaignSummary, Candidate, SegmentConditions } from './index/types'

export type { CampaignSummary, Candidate, SegmentConditions } from './index/types'

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、
// 状態や通信は持たない。送信可否はサーバー側の判定（mailable）に従う。
// 画面は宛先セグメント・メール内容・送信履歴の3セクションに分ける。
export default function CustomerMailsIndexView({
  candidates,
  candidatesTotal,
  candidatesHiddenCount,
  expiringSoonDays,
  maxRank,
  campaigns,
  form,
  selectedIds,
  allSelected,
  subject,
  body,
  errors,
  processing,
  onFormChange,
  onSearch,
  onToggle,
  onToggleAll,
  onSubjectChange,
  onBodyChange,
  onSend,
}: {
  candidates: Candidate[]
  candidatesTotal: number
  candidatesHiddenCount: number
  expiringSoonDays: number
  maxRank: number
  campaigns: CampaignSummary[]
  form: SegmentConditions
  selectedIds: number[]
  allSelected: boolean
  subject: string
  body: string
  errors: Record<string, string | string[]>
  processing: boolean
  onFormChange: (form: SegmentConditions) => void
  onSearch: () => void
  onToggle: (id: number) => void
  onToggleAll: () => void
  onSubjectChange: (value: string) => void
  onBodyChange: (value: string) => void
  onSend: () => void
}) {
  return (
    <div>
      <PageTitle mb="lg">メール通知</PageTitle>
      <SegmentSectionView
        candidates={candidates}
        candidatesTotal={candidatesTotal}
        candidatesHiddenCount={candidatesHiddenCount}
        expiringSoonDays={expiringSoonDays}
        maxRank={maxRank}
        form={form}
        selectedIds={selectedIds}
        allSelected={allSelected}
        onFormChange={onFormChange}
        onSearch={onSearch}
        onToggle={onToggle}
        onToggleAll={onToggleAll}
      />
      <MailContentSectionView
        subject={subject}
        body={body}
        errors={errors}
        processing={processing}
        selectedCount={selectedIds.length}
        onSubjectChange={onSubjectChange}
        onBodyChange={onBodyChange}
        onSend={onSend}
      />
      <CampaignHistorySectionView campaigns={campaigns} />
    </div>
  )
}
