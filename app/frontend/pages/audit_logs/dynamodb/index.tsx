import { Head, router } from '@inertiajs/react'
import { Button, NativeSelect, Text, TextInput } from '@mantine/core'
import { useState } from 'react'
import AuditLogsTable from '../../../components/AuditLogsTable'
import PageTitle from '../../../components/PageTitle'
import SearchPanel from '../../../components/SearchPanel'
import type { AuditLogEntry } from '../indexView'
import type { ValueOption } from '../../../types'

type Filters = { feature: string; user_id: string; date_from: string; date_to: string }

export default function DynamoAuditLogsIndex({
  logs,
  filters,
  next_cursor,
  feature_options,
  message,
}: {
  logs: AuditLogEntry[]
  filters: Filters
  next_cursor: string | null
  feature_options: ValueOption[]
  message: string | null
}) {
  const [form, setForm] = useState(filters)
  const update = (key: keyof Filters, value: string) => setForm({ ...form, [key]: value })
  const search = () => router.get('/audit_logs/dynamodb', form, { preserveState: true })
  const next = () =>
    router.get('/audit_logs/dynamodb', { ...filters, cursor: next_cursor }, { preserveState: true })

  return (
    <>
      <Head title="DynamoDB監査ログ" />
      <PageTitle mb="lg">DynamoDB監査ログ</PageTitle>
      <SearchPanel onSearch={search}>
        <NativeSelect
          label="機能"
          value={form.feature}
          onChange={(event) => update('feature', event.target.value)}
          data={[{ value: '', label: '選択してください' }, ...feature_options]}
        />
        <TextInput
          label="操作ユーザーID"
          type="number"
          min={1}
          value={form.user_id}
          onChange={(event) => update('user_id', event.target.value)}
        />
        <TextInput
          label="日付（から）"
          type="date"
          value={form.date_from}
          onChange={(event) => update('date_from', event.target.value)}
        />
        <TextInput
          label="日付（まで）"
          type="date"
          value={form.date_to}
          onChange={(event) => update('date_to', event.target.value)}
        />
      </SearchPanel>
      <Text size="sm" c="dimmed" mb="md">
        キー設計に合わせ、機能または操作ユーザーIDのどちらかで検索します。結果は新しい順です。
      </Text>
      {message && (
        <Text role="alert" c="red" mb="md">
          {message}
        </Text>
      )}
      <AuditLogsTable logs={logs} />
      {next_cursor && (
        <Button mt="md" variant="subtle" onClick={next}>
          次の20件
        </Button>
      )}
    </>
  )
}
