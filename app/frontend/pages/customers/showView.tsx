import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import {
  Alert,
  Badge,
  Button,
  Card,
  Group,
  NumberInput,
  Paper,
  SegmentedControl,
  Stack,
  Table,
  Text,
  TextInput,
} from '@mantine/core'
import { TriangleAlert } from 'lucide-react'
import Pager, { Pagination } from '../../components/Pager'
import { ScrollableTable, StatusBadge } from '../../components/ui'
import InquiryChat, { InquiryMessageEntry } from '../../components/InquiryChat'
import { formatDateTime, formatNumber } from '../../lib/format'
import type { Customer } from './indexView'
import type { Inquiry } from '../inquiries/indexView'

export type PointTransaction = {
  id: number
  kind: string
  kind_label: string
  points: number
  // 符号付きポイント（増える種別は正、減る種別は負。サーバー側で判定済み）
  signed_points: number
  balance_after: number
  // 手動調整・失効は注文に紐付かないため null、手動調整は理由を持つ
  order_number: string | null
  reason: string | null
  created_at: string
}

// ポイントの付与単位（有効期限ロット）。期限が近いかはサーバー判定
export type PointLot = {
  id: number
  source_label: string
  granted_points: number
  remaining_points: number
  expires_on: string
  expiring_soon: boolean
}

// ポイント手動増減フォームの入力値
export type PointAdjustmentForm = {
  direction: 'increase' | 'decrease'
  points: string
  reason: string
}

export type CustomerOrder = {
  id: number
  order_number: string
  product_label: string
  quantity: number
  delivery_date: string
  status: string
  status_label: string
  // 合計金額（税込）。価格未設定の明細を含む注文では null
  total_amount: number | null
  used_points: number
  earned_points: number
}

export type CustomerInquiry = Inquiry & { messages: InquiryMessageEntry[] }

export type CustomerDetail = Customer & {
  point_lots: PointLot[]
  point_lots_total_count: number
  expiring_soon_points: number
  nearest_point_expires_on: string | null
  point_transactions: PointTransaction[]
  orders: CustomerOrder[]
  orders_total_count: number
  inquiries: CustomerInquiry[]
  inquiries_total_count: number
}
export type { Pagination }

// ポイント有効期限（付与単位のロット）。期限の早い順に表示し、
// 期限が近いロットにはバッジを付ける（判定はサーバー側）
function PointLots({ customer }: { customer: CustomerDetail }) {
  return (
    <>
      <Group justify="space-between" mb="md">
        <PageTitle>ポイント有効期限</PageTitle>
        <Text size="sm" c="dimmed">
          全{formatNumber(customer.point_lots_total_count)}件中 期限の早い順に
          {customer.point_lots.length}件
        </Text>
      </Group>
      {customer.point_lots.length === 0 ? (
        <Text c="dimmed" mb="lg">
          有効なポイントはありません
        </Text>
      ) : (
        <Paper withBorder radius="md" mb="lg" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>有効期限</Table.Th>
                <Table.Th>残りポイント</Table.Th>
                <Table.Th>付与ポイント</Table.Th>
                <Table.Th>種別</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {customer.point_lots.map((lot) => (
                <Table.Tr key={lot.id}>
                  <Table.Td>
                    <Group gap="xs">
                      {lot.expires_on}
                      {lot.expiring_soon && (
                        <Badge variant="light" color="orange">
                          期限間近
                        </Badge>
                      )}
                    </Group>
                  </Table.Td>
                  <Table.Td>{formatNumber(lot.remaining_points)}pt</Table.Td>
                  <Table.Td>{formatNumber(lot.granted_points)}pt</Table.Td>
                  <Table.Td>{lot.source_label}</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
    </>
  )
}

// 注文履歴（直近分）。注文番号から注文一覧の該当注文へ移動できる
function OrderHistory({ customer }: { customer: CustomerDetail }) {
  return (
    <>
      <Group justify="space-between" mb="md">
        <PageTitle>注文履歴</PageTitle>
        <Text size="sm" c="dimmed">
          全{formatNumber(customer.orders_total_count)}件中 直近{customer.orders.length}件
        </Text>
      </Group>
      {customer.orders.length === 0 ? (
        <Text c="dimmed" mb="lg">
          注文履歴はまだありません
        </Text>
      ) : (
        <Paper withBorder radius="md" mb="lg" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>注文番号</Table.Th>
                <Table.Th>商品</Table.Th>
                <Table.Th>個数</Table.Th>
                <Table.Th>金額（税込）</Table.Th>
                <Table.Th>ポイント</Table.Th>
                <Table.Th>配送予定日</Table.Th>
                <Table.Th>ステータス</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {customer.orders.map((order) => (
                <Table.Tr key={order.id}>
                  <Table.Td>
                    <Button
                      component={Link}
                      href={`/orders?order_number=${order.order_number}`}
                      size="xs"
                      variant="subtle"
                      px={0}
                    >
                      {order.order_number}
                    </Button>
                  </Table.Td>
                  <Table.Td>{order.product_label}</Table.Td>
                  <Table.Td>{formatNumber(order.quantity)}</Table.Td>
                  <Table.Td>
                    {order.total_amount === null
                      ? '未設定'
                      : `${formatNumber(order.total_amount)}円`}
                  </Table.Td>
                  <Table.Td>
                    使用 {formatNumber(order.used_points)}pt
                    <Text size="xs" c="dimmed">
                      付与 {formatNumber(order.earned_points)}pt
                    </Text>
                  </Table.Td>
                  <Table.Td>{order.delivery_date}</Table.Td>
                  <Table.Td>
                    <StatusBadge status={order.status} label={order.status_label} />
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}
    </>
  )
}

// 問い合わせ履歴（直近分）。やり取りはチャット形式で表示し、
// 件名から問い合わせ詳細へ移動できる
function InquiryHistory({ customer }: { customer: CustomerDetail }) {
  return (
    <>
      <Group justify="space-between" mb="md">
        <PageTitle>問い合わせ履歴</PageTitle>
        <Text size="sm" c="dimmed">
          全{formatNumber(customer.inquiries_total_count)}件中 直近{customer.inquiries.length}件
        </Text>
      </Group>
      {customer.inquiries.length === 0 ? (
        <Text c="dimmed" mb="lg">
          問い合わせ履歴はまだありません
        </Text>
      ) : (
        <Stack gap="md" mb="lg">
          {customer.inquiries.map((inquiry) => (
            <Card key={inquiry.id} withBorder radius="lg" padding="lg">
              <Group gap="sm" mb="xs">
                <Button
                  component={Link}
                  href={`/inquiries/${inquiry.id}`}
                  size="sm"
                  variant="subtle"
                  px={0}
                  fw={700}
                >
                  {inquiry.subject}
                </Button>
                <StatusBadge status={inquiry.status} label={inquiry.status_label} />
                <Badge variant="light" color="gray">
                  {inquiry.category_label}
                </Badge>
              </Group>
              <Text size="sm" c="dimmed" mb="md">
                関連注文: {inquiry.order_number || '-'} / 受付日時:{' '}
                {formatDateTime(inquiry.received_at)} / 最終更新日時:{' '}
                {formatDateTime(inquiry.updated_at)}
              </Text>
              <InquiryChat messages={inquiry.messages} />
            </Card>
          ))}
        </Stack>
      )}
    </>
  )
}

// ポイントの手動増減フォーム。増減の可否判定はサーバー側で行い、
// ここは入力と送信ボタンだけを持つ
function PointAdjustment({
  adjustment,
  error,
  processing,
  onChange,
  onSubmit,
}: {
  adjustment: PointAdjustmentForm
  error?: string
  processing: boolean
  onChange: (field: keyof PointAdjustmentForm, value: string) => void
  onSubmit: () => void
}) {
  return (
    <Card withBorder radius="lg" padding="lg" mb="lg">
      <PageTitle mb="md">ポイントの手動増減</PageTitle>
      <Stack gap="md">
        {error && (
          <Alert color="red" icon={<TriangleAlert size={18} />}>
            {error}
          </Alert>
        )}
        <Group align="flex-end" gap="md">
          <Stack gap={4}>
            <Text size="sm" fw={500}>
              増減
            </Text>
            <SegmentedControl
              value={adjustment.direction}
              onChange={(value) => onChange('direction', value)}
              data={[
                { value: 'increase', label: '増やす' },
                { value: 'decrease', label: '減らす' },
              ]}
            />
          </Stack>
          <NumberInput
            label="ポイント数"
            description="1以上の整数"
            value={adjustment.points}
            min={1}
            allowDecimal={false}
            onChange={(value) => onChange('points', String(value))}
          />
          <TextInput
            label="理由"
            description="任意。ポイント履歴に残ります"
            value={adjustment.reason}
            onChange={(e) => onChange('reason', e.target.value)}
            style={{ flex: 1, minWidth: 200 }}
          />
          <Button onClick={onSubmit} loading={processing}>
            調整する
          </Button>
        </Group>
      </Stack>
    </Card>
  )
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function CustomerShowView({
  customer,
  pagination,
  onPageChange,
  adjustment,
  adjustmentError,
  adjustmentProcessing,
  onAdjustmentChange,
  onAdjustmentSubmit,
}: {
  customer: CustomerDetail
  pagination: Pagination
  onPageChange: (page: number) => void
  adjustment: PointAdjustmentForm
  adjustmentError?: string
  adjustmentProcessing: boolean
  onAdjustmentChange: (field: keyof PointAdjustmentForm, value: string) => void
  onAdjustmentSubmit: () => void
}) {
  return (
    <div>
      <Group justify="space-between" mb="lg">
        <PageTitle>
          {customer.code} {customer.name}
        </PageTitle>
        <Group gap="sm">
          <Button component={Link} href={`/customers/${customer.id}/edit`} variant="default">
            編集
          </Button>
          <Button component={Link} href="/customers" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Group>

      <Card withBorder radius="lg" padding="lg" mb="lg">
        <Stack gap="xs">
          <Text size="sm">住所: {customer.address || '-'}</Text>
          <Text size="sm">電話: {customer.phone || '-'}</Text>
          <Text size="sm">メール: {customer.email || '-'}</Text>
          <Text size="sm">注文件数: {formatNumber(customer.orders_count)}</Text>
          <Text size="sm">
            ランク: {customer.rank_label}（ポイント還元率{customer.point_rate_percent}%）
          </Text>
          <Text size="sm">累計購入金額: {formatNumber(customer.cumulative_purchase_amount)}円</Text>
          <Text size="lg" fw={700}>
            ポイント残高: {formatNumber(customer.point_balance)}pt
          </Text>
          {customer.expiring_soon_points > 0 && (
            <Text size="sm" c="orange">
              期限が近いポイント（30日以内）: {formatNumber(customer.expiring_soon_points)}pt
              {customer.nearest_point_expires_on &&
                `（最短 ${customer.nearest_point_expires_on} まで）`}
            </Text>
          )}
        </Stack>
      </Card>

      <PointLots customer={customer} />
      <OrderHistory customer={customer} />
      <InquiryHistory customer={customer} />

      <PointAdjustment
        adjustment={adjustment}
        error={adjustmentError}
        processing={adjustmentProcessing}
        onChange={onAdjustmentChange}
        onSubmit={onAdjustmentSubmit}
      />

      <PageTitle mb="md">ポイント履歴</PageTitle>
      {customer.point_transactions.length === 0 ? (
        <Text c="dimmed">ポイント履歴はまだありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <ScrollableTable striped highlightOnHover verticalSpacing="sm">
            <Table.Thead>
              <Table.Tr>
                <Table.Th>日時</Table.Th>
                <Table.Th>種別</Table.Th>
                <Table.Th>ポイント</Table.Th>
                <Table.Th>処理後残高</Table.Th>
                <Table.Th>注文番号</Table.Th>
                <Table.Th>理由</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {customer.point_transactions.map((transaction) => (
                <Table.Tr key={transaction.id}>
                  <Table.Td>{formatDateTime(transaction.created_at)}</Table.Td>
                  <Table.Td>
                    <Badge variant="light">{transaction.kind_label}</Badge>
                  </Table.Td>
                  <Table.Td>
                    {transaction.signed_points > 0 ? '+' : ''}
                    {formatNumber(transaction.signed_points)}pt
                  </Table.Td>
                  <Table.Td>{formatNumber(transaction.balance_after)}pt</Table.Td>
                  <Table.Td>{transaction.order_number || '-'}</Table.Td>
                  <Table.Td>{transaction.reason || '-'}</Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </ScrollableTable>
        </Paper>
      )}

      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
