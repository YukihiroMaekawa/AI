import { Head } from '@inertiajs/react'
import { NativeSelect, Text, TextInput } from '@mantine/core'
import AuditLogsTable from '../../../components/AuditLogsTable'
import PageTitle from '../../../components/PageTitle'
import Pager from '../../../components/Pager'
import SearchPanel from '../../../components/SearchPanel'
import { useListSearch } from '../../../lib/useListSearch'
import type { Pagination, ValueOption } from '../../../types'
import type { AuditLogEntry } from '../indexView'

type Filters = {
  query: string
  feature: string
  channel: string
  date_from: string
  date_to: string
}

export default function ElasticsearchAuditLogsIndex({
  logs,
  pagination,
  filters,
  feature_options,
  channel_options,
  message,
}: {
  logs: AuditLogEntry[]
  pagination: Pagination
  filters: Filters
  feature_options: ValueOption[]
  channel_options: ValueOption[]
  message: string | null
}) {
  const { form, setForm, search, movePage } = useListSearch('/audit_logs/elasticsearch', filters)

  return (
    <>
      <Head title="Elasticsearch監査ログ" />
      <PageTitle mb="lg">Elasticsearch監査ログ</PageTitle>
      <SearchPanel onSearch={search}>
        <TextInput
          label="全文検索"
          value={form.query}
          onChange={(event) => setForm({ ...form, query: event.target.value })}
        />
        <TextInput
          label="日付（から）"
          type="date"
          value={form.date_from}
          onChange={(event) => setForm({ ...form, date_from: event.target.value })}
        />
        <TextInput
          label="日付（まで）"
          type="date"
          value={form.date_to}
          onChange={(event) => setForm({ ...form, date_to: event.target.value })}
        />
        <NativeSelect
          label="機能"
          value={form.feature}
          onChange={(event) => setForm({ ...form, feature: event.target.value })}
          data={[{ value: '', label: 'すべて' }, ...feature_options]}
        />
        <NativeSelect
          label="経路"
          value={form.channel}
          onChange={(event) => setForm({ ...form, channel: event.target.value })}
          data={[{ value: '', label: 'すべて' }, ...channel_options]}
        />
      </SearchPanel>
      {message && (
        <Text role="alert" c="red" mb="md">
          {message}
        </Text>
      )}
      <AuditLogsTable logs={logs} />
      <Pager pagination={pagination} onPageChange={movePage} />
    </>
  )
}
