import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import { Badge, Button, Group, NativeSelect, Paper, Table, Text, TextInput } from '@mantine/core'
import { Download, Plus, Upload } from 'lucide-react'
import LineSummaryCells from '../../components/LineSummaryCells'
import { StatusBadge } from '../../components/ui'
import Pager from '../../components/Pager'
import SearchPanel from '../../components/SearchPanel'
import { selectOptions } from '../../lib/selectOptions'
import { formatNumber } from '../../lib/format'
import type {
  LabeledOption,
  Pagination,
  ScreenPermissions,
  ValueOption,
  StatusInfo,
} from '../../types'

export type Order = {
  id: number
  order_number: string
  product_label: string
  lines: { product_label: string; quantity: number }[]
  quantity: number
  // 合計金額（税込）。価格未設定の明細を含む注文では null
  total_amount: number | null
  customer_id: number
  customer_code: string
  customer_name: string
  customer_label: string
  used_points: number
  earned_points: number
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_area_labels: string[]
  delivery_date: string
  arrival_window_label: string | null
  payment_method_label: string
  // カード決済の状態ラベル（カード以外は「対象外」）とカード登録の要否は
  // サーバー判定。入金データは入金済みのみ（未入金は null）
  payment_status_label: string
  card_registration_required: boolean
  order_payment: { payment_method_label: string; amount: number; received_at: string } | null
  // 操作可否はサーバー側の判定結果（フロントは表示に徹する）
  awaiting_allocation: boolean
  packable: boolean
  boxed: boolean
  editable: boolean
  deletable: boolean
  ticket_issuable: boolean
  ticket_issuances_count: number
  ticket_issuance_status_label: string | null
  overdue: boolean
  days_overdue: number | null
} & StatusInfo

export type OrderFilters = {
  order_number: string
  customer_id: string
  product_variant_id: string
  recipient_name: string
  status: string
  delivery_from: string
  delivery_to: string
}

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない。
// 画面はヘッダー・検索・一覧テーブルの3セクションに分ける。
export default function OrdersIndexView({
  permissions,
  orders,
  pagination,
  productVariants,
  customers,
  statuses,
  form,
  exportHref,
  onFormChange,
  onSearch,
  onDelete,
  onPageChange,
  cardPaymentEnabled,
  onCardPayment,
  onIssueTickets,
}: {
  permissions: ScreenPermissions
  orders: Order[]
  pagination: Pagination
  productVariants: LabeledOption[]
  customers: LabeledOption[]
  statuses: ValueOption[]
  form: OrderFilters
  exportHref: string
  onFormChange: (form: OrderFilters) => void
  onSearch: () => void
  onDelete: (order: Order) => void
  onPageChange: (page: number) => void
  // Stripe のキーが設定されているか（未設定ならカード登録ボタンは無効表示）
  cardPaymentEnabled: boolean
  onCardPayment: (order: Order) => void
  onIssueTickets: (order: Order) => void
}) {
  return (
    <div>
      <OrdersHeader permissions={permissions} exportHref={exportHref} />
      <OrderSearchSection
        productVariants={productVariants}
        customers={customers}
        statuses={statuses}
        form={form}
        onFormChange={onFormChange}
        onSearch={onSearch}
      />
      {!cardPaymentEnabled && (
        <Text c="dimmed" size="sm" mb="sm">
          カード登録・決済は未設定のため利用できません（STRIPE_SECRET_KEY
          を設定すると、クレジットカードの注文でカード登録と履行完了後の決済ができます）
        </Text>
      )}
      <OrdersTable
        permissions={permissions}
        orders={orders}
        onDelete={onDelete}
        cardPaymentEnabled={cardPaymentEnabled}
        onCardPayment={onCardPayment}
        onIssueTickets={onIssueTickets}
      />
      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}

// 見出しとCSV・新規登録の操作
function OrdersHeader({
  permissions,
  exportHref,
}: {
  permissions: ScreenPermissions
  exportHref: string
}) {
  return (
    <Group justify="space-between" mb="lg">
      <PageTitle>注文一覧</PageTitle>
      <Group gap="sm">
        {permissions.create && (
          <Button
            component={Link}
            href="/orders/import"
            variant="default"
            leftSection={<Upload size={16} />}
          >
            CSV取り込み
          </Button>
        )}
        <Button
          component="a"
          href={exportHref}
          variant="default"
          leftSection={<Download size={16} />}
        >
          CSVダウンロード
        </Button>
        {permissions.create && (
          <Button component={Link} href="/orders/new" leftSection={<Plus size={16} />}>
            新規登録
          </Button>
        )}
      </Group>
    </Group>
  )
}

// 検索条件の入力
function OrderSearchSection({
  productVariants,
  customers,
  statuses,
  form,
  onFormChange,
  onSearch,
}: {
  productVariants: LabeledOption[]
  customers: LabeledOption[]
  statuses: ValueOption[]
  form: OrderFilters
  onFormChange: (form: OrderFilters) => void
  onSearch: () => void
}) {
  return (
    <SearchPanel onSearch={onSearch}>
      <TextInput
        label="注文番号"
        value={form.order_number}
        onChange={(e) => onFormChange({ ...form, order_number: e.target.value })}
      />
      <NativeSelect
        label="顧客"
        value={form.customer_id}
        onChange={(e) => onFormChange({ ...form, customer_id: e.target.value })}
        data={selectOptions(customers, 'すべて')}
      />
      <NativeSelect
        label="販売用商品CD"
        value={form.product_variant_id}
        onChange={(e) => onFormChange({ ...form, product_variant_id: e.target.value })}
        data={selectOptions(productVariants, 'すべて')}
      />
      <TextInput
        label="出荷先名"
        value={form.recipient_name}
        onChange={(e) => onFormChange({ ...form, recipient_name: e.target.value })}
      />
      <NativeSelect
        label="ステータス"
        value={form.status}
        onChange={(e) => onFormChange({ ...form, status: e.target.value })}
        data={[{ value: '', label: 'すべて' }, ...statuses]}
      />
      <TextInput
        label="配送予定日（から）"
        type="date"
        value={form.delivery_from}
        onChange={(e) => onFormChange({ ...form, delivery_from: e.target.value })}
      />
      <TextInput
        label="配送予定日（まで）"
        type="date"
        value={form.delivery_to}
        onChange={(e) => onFormChange({ ...form, delivery_to: e.target.value })}
      />
    </SearchPanel>
  )
}

// 注文一覧テーブル（操作可否はサーバー側の判定フラグに従う）
function OrdersTable({
  permissions,
  orders,
  onDelete,
  cardPaymentEnabled,
  onCardPayment,
  onIssueTickets,
}: {
  permissions: ScreenPermissions
  orders: Order[]
  onDelete: (order: Order) => void
  cardPaymentEnabled: boolean
  onCardPayment: (order: Order) => void
  onIssueTickets: (order: Order) => void
}) {
  const actionBtn = (href: string, label: string) => (
    <Button component={Link} href={href} size="xs" variant="subtle">
      {label}
    </Button>
  )

  return orders.length === 0 ? (
    <Text c="dimmed">該当する注文がありません</Text>
  ) : (
    <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
      {/* 決済状態列が増えたため、この一覧だけ最小幅を広げる */}
      <Table.ScrollContainer minWidth={1280}>
        <Table striped highlightOnHover verticalSpacing="sm">
          <Table.Thead>
            <Table.Tr>
              <Table.Th>注文番号</Table.Th>
              <Table.Th>顧客</Table.Th>
              <Table.Th>販売用商品CD</Table.Th>
              <Table.Th>個数</Table.Th>
              <Table.Th>金額（税込）</Table.Th>
              <Table.Th>ポイント</Table.Th>
              <Table.Th>出荷先</Table.Th>
              <Table.Th>配送予定日</Table.Th>
              <Table.Th style={{ whiteSpace: 'nowrap' }}>支払い方法</Table.Th>
              <Table.Th style={{ whiteSpace: 'nowrap' }}>決済状態</Table.Th>
              <Table.Th style={{ whiteSpace: 'nowrap' }}>ステータス</Table.Th>
              <Table.Th>操作</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {orders.map((order) => (
              <Table.Tr key={order.id}>
                <Table.Td>{order.order_number}</Table.Td>
                <Table.Td>{order.customer_label}</Table.Td>
                <LineSummaryCells lines={order.lines} />
                <Table.Td>
                  {order.total_amount === null ? '未設定' : `${formatNumber(order.total_amount)}円`}
                </Table.Td>
                <Table.Td>
                  使用 {order.used_points}pt
                  <Text size="xs" c="dimmed">
                    付与 {order.earned_points}pt
                  </Text>
                </Table.Td>
                <Table.Td>
                  {order.recipient_name}
                  <Text size="xs" c="dimmed">
                    {order.recipient_address}
                  </Text>
                  <Text size="xs" c="dimmed">
                    配送エリア: {order.delivery_area_labels.join('、') || '未判定'}
                  </Text>
                  {order.recipient_phone && (
                    <Text size="xs" c="dimmed">
                      {order.recipient_phone}
                    </Text>
                  )}
                </Table.Td>
                <Table.Td>
                  {order.delivery_date}
                  {order.arrival_window_label && (
                    <Text size="xs" c="dimmed">
                      到着予測: {order.arrival_window_label}
                    </Text>
                  )}
                  {order.overdue && (
                    <Badge color="red" variant="light" radius="sm" ml={6}>
                      遅延 {order.days_overdue} 日
                    </Badge>
                  )}
                </Table.Td>
                <Table.Td>{order.payment_method_label}</Table.Td>
                <Table.Td>
                  {order.payment_status_label}
                  {order.order_payment && (
                    <Text size="xs" c="dimmed">
                      入金 {formatNumber(order.order_payment.amount)}円（
                      {order.order_payment.received_at}）
                    </Text>
                  )}
                  {order.card_registration_required && permissions.update && (
                    <Button
                      size="xs"
                      variant="subtle"
                      disabled={!cardPaymentEnabled}
                      onClick={() => onCardPayment(order)}
                    >
                      カード登録
                    </Button>
                  )}
                </Table.Td>
                <Table.Td style={{ whiteSpace: 'nowrap' }}>
                  <StatusBadge status={order.status} label={order.status_label} />
                  {order.ticket_issuance_status_label && (
                    <Text size="xs">{order.ticket_issuance_status_label}</Text>
                  )}
                </Table.Td>
                <Table.Td>
                  <Group gap={2} wrap="nowrap">
                    {order.awaiting_allocation &&
                      actionBtn(`/orders/${order.id}/allocation`, '引当')}
                    {order.packable && (
                      <>
                        {actionBtn(`/orders/${order.id}/allocation`, '引当内容')}
                        {actionBtn(`/packings`, '箱割り')}
                      </>
                    )}
                    {order.boxed && (
                      <>
                        {actionBtn(`/packings`, '伝票')}
                        {actionBtn(`/shipments`, '出庫')}
                      </>
                    )}
                    {order.ticket_issuable && permissions.update && (
                      <Button size="xs" variant="subtle" onClick={() => onIssueTickets(order)}>
                        発券済みにする
                      </Button>
                    )}
                    {order.ticket_issuances_count > 0 &&
                      permissions.update &&
                      actionBtn(
                        `/orders/${order.id}/ticket_issuances`,
                        `発券情報（${order.ticket_issuances_count}枚）`,
                      )}
                    {order.editable &&
                      permissions.update &&
                      actionBtn(`/orders/${order.id}/edit`, '編集')}
                    {order.deletable && permissions.destroy && (
                      <Button
                        size="xs"
                        variant="subtle"
                        color="red"
                        onClick={() => onDelete(order)}
                      >
                        削除
                      </Button>
                    )}
                  </Group>
                </Table.Td>
              </Table.Tr>
            ))}
          </Table.Tbody>
        </Table>
      </Table.ScrollContainer>
    </Paper>
  )
}
