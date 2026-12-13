import { Link } from '@inertiajs/react'
import {
  Badge,
  Button,
  Card,
  Checkbox,
  Group,
  Paper,
  Stack,
  Table,
  Text,
  Textarea,
  TextInput,
} from '@mantine/core'
import { Mail, Search } from 'lucide-react'
import PageTitle from '../../components/PageTitle'
import { ScrollableTable } from '../../components/ui'
import { errText, formatDateTime, formatNumber } from '../../lib/format'

export type Candidate = {
  id: number
  code: string
  name: string
  email: string
  point_balance: number
  rank: number
  rank_label: string
  orders_count: number
  last_ordered_at: string | null
  mailable: boolean
}

export type SegmentConditions = {
  min_point_balance: string
  min_orders_count: string
  min_rank: string
  last_order_before_days: string
  include_never_ordered: string
}

export type CampaignSummary = {
  id: number
  subject: string
  recipients_count: number
  sent_count: number
  batch_run_id: number | null
  created_at: string
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、
// 状態や通信は持たない。送信可否はサーバー側の判定（mailable）に従う。
// 画面は宛先セグメント・メール内容・送信履歴の3セクションに分ける。
export default function CustomerMailsIndexView({
  candidates,
  campaigns,
  form,
  selectedIds,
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
  campaigns: CampaignSummary[]
  form: SegmentConditions
  selectedIds: number[]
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
      <SegmentSection
        candidates={candidates}
        form={form}
        selectedIds={selectedIds}
        onFormChange={onFormChange}
        onSearch={onSearch}
        onToggle={onToggle}
        onToggleAll={onToggleAll}
      />
      <MailContentSection
        subject={subject}
        body={body}
        errors={errors}
        processing={processing}
        selectedCount={selectedIds.length}
        onSubjectChange={onSubjectChange}
        onBodyChange={onBodyChange}
        onSend={onSend}
      />
      <CampaignHistorySection campaigns={campaigns} />
    </div>
  )
}

// 宛先セグメントの条件入力と候補一覧
function SegmentSection({
  candidates,
  form,
  selectedIds,
  onFormChange,
  onSearch,
  onToggle,
  onToggleAll,
}: {
  candidates: Candidate[]
  form: SegmentConditions
  selectedIds: number[]
  onFormChange: (form: SegmentConditions) => void
  onSearch: () => void
  onToggle: (id: number) => void
  onToggleAll: () => void
}) {
  const mailableCount = candidates.filter((candidate) => candidate.mailable).length

  return (
    <Card withBorder radius="lg" padding="lg" mb="lg">
      <Text fw={600} mb="sm">
        宛先セグメント
      </Text>
      <form
        onSubmit={(e) => {
          e.preventDefault()
          onSearch()
        }}
      >
        <Group align="flex-end">
          <TextInput
            label="ポイント残高（以上）"
            type="number"
            min={0}
            value={form.min_point_balance}
            onChange={(e) => onFormChange({ ...form, min_point_balance: e.target.value })}
          />
          <TextInput
            label="注文件数（以上）"
            type="number"
            min={0}
            value={form.min_orders_count}
            onChange={(e) => onFormChange({ ...form, min_orders_count: e.target.value })}
          />
          <TextInput
            label="ランク（以上）"
            type="number"
            min={1}
            max={5}
            value={form.min_rank}
            onChange={(e) => onFormChange({ ...form, min_rank: e.target.value })}
          />
          <TextInput
            label="最終注文から（日以上）"
            type="number"
            min={0}
            value={form.last_order_before_days}
            onChange={(e) => onFormChange({ ...form, last_order_before_days: e.target.value })}
          />
          <Checkbox
            label="未注文の顧客も含める"
            checked={form.include_never_ordered === 'true'}
            onChange={(e) =>
              onFormChange({
                ...form,
                include_never_ordered: e.currentTarget.checked ? 'true' : '',
              })
            }
            pb={8}
          />
          <Button type="submit" variant="default" leftSection={<Search size={16} />}>
            絞り込む
          </Button>
        </Group>
      </form>

      <Text size="sm" c="dimmed" mt="md" mb="xs">
        候補 {candidates.length}件（送信可能 {mailableCount}件）／ 選択中 {selectedIds.length}件
      </Text>
      {candidates.length === 0 ? (
        <Text c="dimmed" size="sm">
          条件に合う顧客がいません
        </Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th w={36}>
                  <Checkbox
                    aria-label="送信可能な顧客をすべて選択"
                    checked={mailableCount > 0 && selectedIds.length === mailableCount}
                    onChange={onToggleAll}
                  />
                </Table.Th>
                <Table.Th>顧客コード</Table.Th>
                <Table.Th>名称</Table.Th>
                <Table.Th>メール</Table.Th>
                <Table.Th>ポイント残高</Table.Th>
                <Table.Th>ランク</Table.Th>
                <Table.Th>注文件数</Table.Th>
                <Table.Th>最終注文日</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {candidates.map((candidate) => (
                <Table.Tr key={candidate.id}>
                  <Table.Td>
                    <Checkbox
                      aria-label={`${candidate.code} を選択`}
                      checked={selectedIds.includes(candidate.id)}
                      disabled={!candidate.mailable}
                      onChange={() => onToggle(candidate.id)}
                    />
                  </Table.Td>
                  <Table.Td>{candidate.code}</Table.Td>
                  <Table.Td>{candidate.name}</Table.Td>
                  <Table.Td>
                    {candidate.mailable ? (
                      candidate.email
                    ) : (
                      <Badge color="gray" variant="light">
                        メール未登録（対象外）
                      </Badge>
                    )}
                  </Table.Td>
                  <Table.Td>{formatNumber(candidate.point_balance)}pt</Table.Td>
                  <Table.Td>{candidate.rank_label}</Table.Td>
                  <Table.Td>{formatNumber(candidate.orders_count)}</Table.Td>
                  <Table.Td>
                    {candidate.last_ordered_at
                      ? formatDateTime(candidate.last_ordered_at).slice(0, 10)
                      : '未注文'}
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
    </Card>
  )
}

// メールの件名・本文と送信ボタン
function MailContentSection({
  subject,
  body,
  errors,
  processing,
  selectedCount,
  onSubjectChange,
  onBodyChange,
  onSend,
}: {
  subject: string
  body: string
  errors: Record<string, string | string[]>
  processing: boolean
  selectedCount: number
  onSubjectChange: (value: string) => void
  onBodyChange: (value: string) => void
  onSend: () => void
}) {
  return (
    <Card withBorder radius="lg" padding="lg" mb="lg">
      <Text fw={600} mb="sm">
        メール内容
      </Text>
      <Stack>
        <TextInput
          label="件名"
          value={subject}
          error={errText(errors.subject)}
          onChange={(e) => onSubjectChange(e.target.value)}
        />
        <Textarea
          label="本文"
          autosize
          minRows={6}
          value={body}
          error={errText(errors.body)}
          onChange={(e) => onBodyChange(e.target.value)}
        />
        {errText(errors.customer_mail_deliveries) && (
          <Text c="red" size="sm">
            {errText(errors.customer_mail_deliveries)}
          </Text>
        )}
        <Group justify="flex-end">
          <Button
            leftSection={<Mail size={16} />}
            disabled={selectedCount === 0 || processing}
            onClick={onSend}
          >
            選択した{selectedCount}件へ送信する
          </Button>
        </Group>
      </Stack>
    </Card>
  )
}

// 送信履歴の一覧
function CampaignHistorySection({ campaigns }: { campaigns: CampaignSummary[] }) {
  return (
    <Card withBorder radius="lg" padding="lg">
      <Text fw={600} mb="sm">
        送信履歴
      </Text>
      {campaigns.length === 0 ? (
        <Text c="dimmed" size="sm">
          まだ送信履歴がありません
        </Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>送信日時</Table.Th>
                <Table.Th>件名</Table.Th>
                <Table.Th>宛先</Table.Th>
                <Table.Th>送信済み</Table.Th>
                <Table.Th>操作</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {campaigns.map((campaign) => (
                <Table.Tr key={campaign.id}>
                  <Table.Td>{formatDateTime(campaign.created_at)}</Table.Td>
                  <Table.Td>{campaign.subject}</Table.Td>
                  <Table.Td>{formatNumber(campaign.recipients_count)}件</Table.Td>
                  <Table.Td>{formatNumber(campaign.sent_count)}件</Table.Td>
                  <Table.Td>
                    <Button
                      component={Link}
                      href={`/customer_mails/${campaign.id}`}
                      size="xs"
                      variant="subtle"
                    >
                      詳細
                    </Button>
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
    </Card>
  )
}
