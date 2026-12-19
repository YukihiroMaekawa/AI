import { Head } from '@inertiajs/react'
import { Button, NativeSelect, Text, TextInput } from '@mantine/core'
import { useEffect, useRef, useState } from 'react'
import AuditLogsTable from '../../../components/AuditLogsTable'
import PageTitle from '../../../components/PageTitle'
import Pager from '../../../components/Pager'
import SearchPanel from '../../../components/SearchPanel'
import { subscribeElasticsearchAuditLogs } from '../../../lib/cable'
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
  const [liveLogs, setLiveLogs] = useState(logs)
  const [paused, setPaused] = useState(false)
  const pausedRef = useRef(paused)
  const pendingLogs = useRef<AuditLogEntry[]>([])

  useEffect(() => setLiveLogs(logs), [logs])

  useEffect(() => {
    pausedRef.current = paused
  }, [paused])

  useEffect(() => {
    pendingLogs.current = []
  }, [filters])

  useEffect(() => {
    if (paused || pendingLogs.current.length === 0) return

    const queuedLogs = pendingLogs.current
    pendingLogs.current = []
    setLiveLogs((current) =>
      [
        ...queuedLogs,
        ...current.filter((currentLog) => !queuedLogs.some((log) => log.id === currentLog.id)),
      ].slice(0, 20),
    )
  }, [paused])

  useEffect(() => {
    if (pagination.page !== 1 || message) return

    return subscribeElasticsearchAuditLogs(filters, (log) => {
      if (pausedRef.current) {
        pendingLogs.current = [
          log,
          ...pendingLogs.current.filter((pendingLog) => pendingLog.id !== log.id),
        ].slice(0, 20)
        return
      }

      setLiveLogs((current) =>
        [log, ...current.filter((currentLog) => currentLog.id !== log.id)].slice(0, 20),
      )
    })
  }, [filters, message, pagination.page])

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
      {!message && (
        <Button mb="md" disabled={pagination.page !== 1} onClick={() => setPaused(!paused)}>
          {paused ? 'ライブ再開' : 'ライブ一時停止'}
        </Button>
      )}
      <AuditLogsTable logs={liveLogs} />
      <Pager pagination={pagination} onPageChange={movePage} />
    </>
  )
}
