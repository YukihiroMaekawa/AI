import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, NumberInput, Paper, Stack, Text } from '@mantine/core'
import { DateInput } from '@mantine/dates'
import { Plus, Trash2 } from 'lucide-react'
import { errText } from '../../lib/format'
import type { LabeledOption } from '../../types'

export type PurchaseOrderLineForm = {
  product_id: number | string
  quantity: number
  unit_price: number
  tax_rate: number
}

export type PurchaseOrderFormData = {
  supplier_id: number | string
  warehouse_id: number | string
  order_date: string
  desired_delivery_date: string
  lines: PurchaseOrderLineForm[]
}

// 商品の選択肢（既定仕入先の自動補完用に default_supplier_id を含む）
export type PurchaseOrderProductOption = LabeledOption & {
  default_supplier_id: number | null
}

export type TaxRateOption = { value: number; label: string }

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない。
// 金額・税額の計算はサーバー側だけが行うため、フォームでは合計を表示しない
export default function PurchaseOrderFormView({
  data,
  errors,
  processing,
  suppliers,
  warehouses,
  products,
  taxRates,
  submitLabel,
  onFieldChange,
  onLineChange,
  onAddLine,
  onRemoveLine,
  onSubmit,
}: {
  data: PurchaseOrderFormData
  errors: Partial<Record<string, string | string[]>>
  processing: boolean
  suppliers: LabeledOption[]
  warehouses: LabeledOption[]
  products: PurchaseOrderProductOption[]
  taxRates: TaxRateOption[]
  submitLabel: string
  onFieldChange: (field: string, value: string | number) => void
  onLineChange: (index: number, field: keyof PurchaseOrderLineForm, value: string | number) => void
  onAddLine: () => void
  onRemoveLine: (index: number) => void
  onSubmit: () => void
}) {
  return (
    <Paper
      component="form"
      onSubmit={(e: React.FormEvent) => {
        e.preventDefault()
        onSubmit()
      }}
      withBorder
      radius="md"
      p="lg"
      maw={820}
    >
      <Stack>
        <NativeSelect
          label="発注先（仕入先）"
          description="商品を選ぶと、商品マスターの既定仕入先が自動で入ります（発注先が未選択の場合）"
          value={data.supplier_id}
          onChange={(e) => onFieldChange('supplier_id', e.target.value)}
          data={[
            { value: '', label: '選択してください' },
            ...suppliers.map((s) => ({ value: String(s.id), label: s.label })),
          ]}
          error={errText(errors.supplier_id)}
        />
        <NativeSelect
          label="納品先倉庫"
          value={data.warehouse_id}
          onChange={(e) => onFieldChange('warehouse_id', e.target.value)}
          data={[
            { value: '', label: '選択してください' },
            ...warehouses.map((w) => ({ value: String(w.id), label: w.label })),
          ]}
          error={errText(errors.warehouse_id)}
        />

        <div>
          <Text size="sm" fw={500} mb="xs">
            発注明細（商品×個数×税抜単価×税率）
          </Text>
          <Stack gap="xs">
            {data.lines.map((line, index) => (
              <Group key={index} align="flex-end" wrap="nowrap">
                <NativeSelect
                  label={index === 0 ? '商品' : undefined}
                  value={line.product_id}
                  onChange={(e) => onLineChange(index, 'product_id', e.target.value)}
                  data={[
                    { value: '', label: '選択してください' },
                    ...products.map((p) => ({ value: String(p.id), label: p.label })),
                  ]}
                  style={{ flex: 1 }}
                />
                <NumberInput
                  label={index === 0 ? '個数' : undefined}
                  min={1}
                  step={1}
                  value={line.quantity}
                  onChange={(value) => onLineChange(index, 'quantity', Number(value))}
                  w={90}
                />
                <NumberInput
                  label={index === 0 ? '単価（税抜・円）' : undefined}
                  min={0}
                  step={1}
                  value={line.unit_price}
                  onChange={(value) => onLineChange(index, 'unit_price', Number(value))}
                  w={140}
                />
                <NativeSelect
                  label={index === 0 ? '税率' : undefined}
                  value={line.tax_rate}
                  onChange={(e) => onLineChange(index, 'tax_rate', Number(e.target.value))}
                  data={taxRates.map((rate) => ({ value: String(rate.value), label: rate.label }))}
                  w={90}
                />
                <Button
                  variant="subtle"
                  color="red"
                  px="xs"
                  disabled={data.lines.length <= 1}
                  onClick={() => onRemoveLine(index)}
                  aria-label="明細を削除"
                >
                  <Trash2 size={16} />
                </Button>
              </Group>
            ))}
          </Stack>
          <Button
            variant="light"
            size="xs"
            mt="xs"
            leftSection={<Plus size={14} />}
            onClick={onAddLine}
          >
            明細を追加
          </Button>
          {errText(errors.purchase_order_lines) && (
            <Text size="sm" c="red" mt="xs">
              {errText(errors.purchase_order_lines)}
            </Text>
          )}
          <Text size="xs" c="dimmed" mt="xs">
            小計・税額・合計は保存後に詳細画面で表示します（税額は税率ごとに切り捨て）
          </Text>
        </div>

        <Group grow>
          <DateInput
            label="発注日"
            valueFormat="YYYY-MM-DD"
            value={data.order_date || null}
            onChange={(value) => onFieldChange('order_date', value ?? '')}
            error={errText(errors.order_date)}
          />
          <DateInput
            label="納品希望日"
            valueFormat="YYYY-MM-DD"
            value={data.desired_delivery_date || null}
            onChange={(value) => onFieldChange('desired_delivery_date', value ?? '')}
            error={errText(errors.desired_delivery_date)}
          />
        </Group>
        <Group mt="xs">
          <Button type="submit" loading={processing}>
            {submitLabel}
          </Button>
          <Button component={Link} href="/purchase_orders" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Stack>
    </Paper>
  )
}
