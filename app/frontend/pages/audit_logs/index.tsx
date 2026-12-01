import { Head } from '@inertiajs/react'
import AuditLogsIndexView, { AuditLogEntry, AuditLogFilters } from './indexView'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination } from '../../components/Pager'

type ValueOption = { value: string; label: string }

// コンテナコンポーネント: 検索・ページ移動の通信を担当し、描画は View に委ねる
export default function AuditLogsIndex({
  logs,
  pagination,
  filters,
  feature_options,
  channel_options,
}: {
  logs: AuditLogEntry[]
  pagination: Pagination
  filters: AuditLogFilters
  feature_options: ValueOption[]
  channel_options: ValueOption[]
}) {
  const { form, setForm, search, movePage } = useListSearch('/audit_logs', filters)

  return (
    <>
      <Head title="監査ログ" />
      <AuditLogsIndexView
        logs={logs}
        pagination={pagination}
        featureOptions={feature_options}
        channelOptions={channel_options}
        form={form}
        onFormChange={setForm}
        onSearch={search}
        onPageChange={movePage}
      />
    </>
  )
}
