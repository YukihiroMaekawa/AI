import AuditLogsTable from '../../components/AuditLogsTable'
import PageTitle from '../../components/PageTitle'
import { NativeSelect, TextInput } from '@mantine/core'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import type { Pagination, ValueOption } from '../../types'

export type AuditLogChange = {
  field: string
  field_label: string
  before: unknown
  after: unknown
}

export type AuditLogEntry = {
  id: number
  occurred_at: string | null
  channel: string
  channel_label: string
  feature: string
  feature_label: string
  action: string
  action_label: string
  subject_label: string | null
  ip_address: string | null
  user_label: string | null
  result_label: string
  result_color: string
  status_code: number | null
  changes: AuditLogChange[]
  batch_run_id: number | null
  error: string | null
}

export type AuditLogFilters = {
  date_from: string
  date_to: string
  feature: string
  channel: string
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない
export default function AuditLogsIndexView({
  logs,
  pagination,
  featureOptions,
  channelOptions,
  form,
  onFormChange,
  onSearch,
  onPageChange,
}: {
  logs: AuditLogEntry[]
  pagination: Pagination
  featureOptions: ValueOption[]
  channelOptions: ValueOption[]
  form: AuditLogFilters
  onFormChange: (form: AuditLogFilters) => void
  onSearch: () => void
  onPageChange: (page: number) => void
}) {
  return (
    <div>
      <PageTitle mb="lg">PostgreSQL監査ログ</PageTitle>

      <SearchPanel onSearch={onSearch}>
        <TextInput
          label="日付（から）"
          type="date"
          value={form.date_from}
          onChange={(e) => onFormChange({ ...form, date_from: e.target.value })}
        />
        <TextInput
          label="日付（まで）"
          type="date"
          value={form.date_to}
          onChange={(e) => onFormChange({ ...form, date_to: e.target.value })}
        />
        <NativeSelect
          label="機能"
          value={form.feature}
          onChange={(e) => onFormChange({ ...form, feature: e.target.value })}
          data={[{ value: '', label: 'すべて' }, ...featureOptions]}
        />
        <NativeSelect
          label="経路"
          value={form.channel}
          onChange={(e) => onFormChange({ ...form, channel: e.target.value })}
          data={[{ value: '', label: 'すべて' }, ...channelOptions]}
        />
      </SearchPanel>

      <AuditLogsTable logs={logs} />

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
