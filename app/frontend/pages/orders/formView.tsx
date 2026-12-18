import { Link } from '@inertiajs/react'
import {
  Button,
  Group,
  NativeSelect,
  NumberInput,
  Paper,
  Stack,
  Table,
  Text,
  Textarea,
  TextInput,
} from '@mantine/core'
import { DateInput } from '@mantine/dates'
import FormPaper from '../../components/FormPaper'
import LineItemsEditor from '../../components/LineItemsEditor'
import { errText, formatNumber } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption, ValueOption } from '../../types'

export type OrderLineForm = { product_variant_id: number | string; quantity: number }

// 金額表示用（サーバー側で計算済み。編集画面でのみ渡される）
export type OrderAmounts = {
  lines: {
    product_label: string
    quantity: number
    unit_price: number | null
    tax_rate: number | null
    amount: number | null
    coupon_code: string | null
    coupon_discount_amount: number
  }[]
  subtotal: number | null
  tax_breakdown: { tax_rate: number; taxable_amount: number; tax_amount: number }[]
  tax_total: number | null
  discount_total: number | null
  point_discount_amount: number | null
  total_amount: number | null
}

// ポイント表示（残高・期限・利用可能上限・付与見込み。計算はサーバー側）
export type OrderPointPreview = {
  customer_id: number
  point_balance: number
  current_used_points: number
  available_points: number
  expiring_soon_points: number
  expiring_soon_days: number
  nearest_point_expires_on: string | null
  rank_label: string
  point_rate_percent: number
  total_before_points: number | null
  usable_limit: number | null
  earned_points_estimate: number | null
}

export type OrderFormData = {
  order_number: string
  customer_id: number | string
  used_points: number
  recipient_name: string
  recipient_address: string
  recipient_phone: string
  delivery_date: string
  status_label: string
  carrier: string
  payment_method: string
  lines: OrderLineForm[]
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
export default function OrderFormView({
  data,
  errors,
  processing,
  productVariants,
  customers,
  carriers,
  paymentMethods,
  submitLabel,
  numberReadOnly,
  amounts,
  customerReadOnly,
  readOnly,
  pointPreview,
  pointPreviewError,
  onUseAllPoints,
  onFieldChange,
  onLineChange,
  onAddLine,
  onRemoveLine,
  onSubmit,
}: {
  data: OrderFormData
  errors: Partial<Record<string, string | string[]>>
  processing: boolean
  productVariants: LabeledOption[]
  customers: LabeledOption[]
  carriers: ValueOption[]
  paymentMethods: ValueOption[]
  submitLabel: string
  numberReadOnly?: boolean
  amounts?: OrderAmounts
  customerReadOnly?: boolean
  readOnly?: boolean
  pointPreview?: OrderPointPreview | null
  pointPreviewError?: string | null
  onUseAllPoints?: () => void
  onFieldChange: (field: keyof OrderFormData, value: string | number) => void
  onLineChange: (index: number, field: keyof OrderLineForm, value: string | number) => void
  onAddLine: () => void
  onRemoveLine: (index: number) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={720}>
      <fieldset disabled={readOnly} style={{ border: 0, margin: 0, padding: 0 }}>
        <Stack>
          <TextInput
            label="注文番号"
            value={data.order_number}
            readOnly={numberReadOnly}
            onChange={(e) => onFieldChange('order_number', e.target.value)}
            error={errText(errors.order_number)}
          />

          {amounts && <OrderAmountsSummary amounts={amounts} />}
          <NativeSelect
            label="顧客"
            description={
              customerReadOnly
                ? '顧客は注文登録後に変更できません。使用ポイントは未出荷の間だけ変更できます'
                : undefined
            }
            value={String(data.customer_id ?? '')}
            disabled={customerReadOnly}
            onChange={(e) => onFieldChange('customer_id', e.target.value)}
            data={selectOptions(customers, '選択してください')}
            error={errText(errors.customer_id ?? errors.customer)}
          />
          <Group align="flex-end" wrap="nowrap">
            <NumberInput
              label="使用ポイント"
              description="1pt＝1円の割引として注文合計から引きます。使えるのは残高と注文金額（クーポン割引後）の小さい方までです"
              value={data.used_points}
              min={0}
              allowDecimal={false}
              onChange={(value) =>
                onFieldChange('used_points', typeof value === 'number' ? value : 0)
              }
              error={errText(errors.used_points)}
              style={{ flex: 1 }}
            />
            <Button
              variant="light"
              onClick={onUseAllPoints}
              disabled={
                !pointPreview ||
                pointPreview.usable_limit === null ||
                pointPreview.usable_limit <= 0
              }
            >
              全額利用
            </Button>
          </Group>
          <PointPreviewSummary preview={pointPreview} error={pointPreviewError} />

          <LineItemsEditor
            title="注文明細（販売用商品CD×個数）"
            lines={data.lines}
            productVariants={productVariants}
            productLabel="販売用商品CD"
            errorText={errText(errors.order_lines)}
            onLineChange={onLineChange}
            onAddLine={onAddLine}
            onRemoveLine={onRemoveLine}
          />

          <TextInput
            label="出荷先名"
            value={data.recipient_name}
            onChange={(e) => onFieldChange('recipient_name', e.target.value)}
            error={errText(errors.recipient_name)}
          />
          <Textarea
            label="出荷先住所"
            rows={2}
            value={data.recipient_address}
            onChange={(e) => onFieldChange('recipient_address', e.target.value)}
            error={errText(errors.recipient_address)}
          />
          <TextInput
            label="電話番号（任意）"
            value={data.recipient_phone}
            onChange={(e) => onFieldChange('recipient_phone', e.target.value)}
            error={errText(errors.recipient_phone)}
          />
          <DateInput
            label="配送予定日"
            valueFormat="YYYY-MM-DD"
            value={data.delivery_date || null}
            onChange={(value) => onFieldChange('delivery_date', value ?? '')}
            error={errText(errors.delivery_date)}
          />
          <TextInput
            label="ステータス"
            description="ステータスは引当・箱割り・出庫などの業務フローで変わります"
            value={data.status_label}
            readOnly
          />
          <NativeSelect
            label="配送業者"
            value={data.carrier}
            onChange={(e) => onFieldChange('carrier', e.target.value)}
            data={carriers}
            error={errText(errors.carrier)}
          />
          <NativeSelect
            label="支払い方法"
            value={data.payment_method}
            onChange={(e) => onFieldChange('payment_method', e.target.value)}
            data={[{ value: '', label: '選択してください' }, ...paymentMethods]}
            error={errText(errors.payment_method)}
          />
          <Group mt="xs">
            <Button type="submit" loading={processing}>
              {submitLabel}
            </Button>
            <Button component={Link} href="/orders" variant="subtle" color="gray">
              一覧に戻る
            </Button>
          </Group>
        </Stack>
      </fieldset>
    </FormPaper>
  )
}

// 選択中顧客のポイント表示（残高・期限・利用可能上限・付与見込み）。
// 値はすべてサーバー側（Orders::PointPreview）の計算結果をそのまま出す
function PointPreviewSummary({
  preview,
  error,
}: {
  preview?: OrderPointPreview | null
  error?: string | null
}) {
  if (error) {
    return (
      <Text size="sm" c="red">
        {error}
      </Text>
    )
  }
  if (!preview) return null
  return (
    <Paper withBorder radius="md" p="sm">
      <Stack gap={2}>
        <Group justify="space-between">
          <Text size="sm">ポイント残高</Text>
          <Text size="sm">
            {formatNumber(preview.point_balance)}pt
            {preview.current_used_points > 0 &&
              `（現在の使用分 ${formatNumber(preview.current_used_points)}pt を含めると利用可能 ${formatNumber(preview.available_points)}pt）`}
          </Text>
        </Group>
        <Group justify="space-between">
          <Text size="sm">期限が近いポイント（{preview.expiring_soon_days}日以内）</Text>
          <Text size="sm">
            {formatNumber(preview.expiring_soon_points)}pt
            {preview.nearest_point_expires_on &&
              `（最短の有効期限 ${preview.nearest_point_expires_on}）`}
          </Text>
        </Group>
        <Group justify="space-between">
          <Text size="sm">利用可能上限</Text>
          <Text size="sm">
            {preview.usable_limit === null
              ? '明細を入力すると表示されます'
              : `${formatNumber(preview.usable_limit)}pt`}
          </Text>
        </Group>
        <Group justify="space-between">
          <Text size="sm">
            付与見込み（{preview.rank_label}・還元率{preview.point_rate_percent}%）
          </Text>
          <Text size="sm">
            {preview.earned_points_estimate === null
              ? '明細を入力すると表示されます'
              : `${formatNumber(preview.earned_points_estimate)}pt`}
          </Text>
        </Group>
      </Stack>
    </Paper>
  )
}

// 金額の内訳表示（単価は注文時点のスナップショット。計算はサーバー側で済んでいる）
function OrderAmountsSummary({ amounts }: { amounts: OrderAmounts }) {
  if (amounts.total_amount === null) {
    return (
      <Paper withBorder radius="md" p="sm">
        <Text size="sm" c="dimmed">
          金額: 未設定（販売金額が未設定の販売用商品CDを含むため、金額を計算できません）
        </Text>
      </Paper>
    )
  }
  return (
    <Paper withBorder radius="md" p="sm">
      <Text fw={700} mb="xs">
        金額
      </Text>
      <Table verticalSpacing="xs">
        <Table.Thead>
          <Table.Tr>
            <Table.Th>販売用商品CD</Table.Th>
            <Table.Th>個数</Table.Th>
            <Table.Th>単価（税抜）</Table.Th>
            <Table.Th>税率</Table.Th>
            <Table.Th>金額（税抜）</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {amounts.lines.map((line, index) => (
            <Table.Tr key={index}>
              <Table.Td>{line.product_label}</Table.Td>
              <Table.Td>{line.quantity}</Table.Td>
              <Table.Td>{formatNumber(line.unit_price)}円</Table.Td>
              <Table.Td>{line.tax_rate}%</Table.Td>
              <Table.Td>{formatNumber(line.amount)}円</Table.Td>
              <Table.Td>
                {line.coupon_code
                  ? `${line.coupon_code}（−${formatNumber(line.coupon_discount_amount)}円）`
                  : '−'}
              </Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </Table>
      <Stack gap={2} mt="sm">
        <Group justify="space-between">
          <Text size="sm">小計（税抜）</Text>
          <Text size="sm">{formatNumber(amounts.subtotal)}円</Text>
        </Group>
        {amounts.tax_breakdown.map((row) => (
          <Group justify="space-between" key={row.tax_rate}>
            <Text size="sm">
              消費税（{row.tax_rate}%対象 {formatNumber(row.taxable_amount)}円）
            </Text>
            <Text size="sm">{formatNumber(row.tax_amount)}円</Text>
          </Group>
        ))}
        {amounts.discount_total !== null && amounts.discount_total > 0 && (
          <Group justify="space-between">
            <Text size="sm">クーポン割引</Text>
            <Text size="sm">−{formatNumber(amounts.discount_total)}円</Text>
          </Group>
        )}
        {amounts.point_discount_amount !== null && amounts.point_discount_amount > 0 && (
          <Group justify="space-between">
            <Text size="sm">ポイント割引</Text>
            <Text size="sm">−{formatNumber(amounts.point_discount_amount)}円</Text>
          </Group>
        )}
        <Group justify="space-between">
          <Text fw={700}>合計（税込）</Text>
          <Text fw={700}>{formatNumber(amounts.total_amount)}円</Text>
        </Group>
      </Stack>
    </Paper>
  )
}
