import { Link } from '@inertiajs/react'
import { Button, Group, NativeSelect, NumberInput, Paper, Stack, Text, Title } from '@mantine/core'
import { errText } from '../../lib/format'

export type DisposalStockInfo = {
  id: number
  product_label: string
  shelf_label: string
  lot_number: string
  expiry_date: string | null
  quantity: number
  allocated_quantity: number
  expired_quantity: number
}

export type DisposalReasonOption = {
  id: number
  label: string
  expired: boolean
}

export type StockDisposalFormData = {
  disposal_reason_id: string
  quantity: number
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
// （廃棄可否の判定はサーバー側の StockDisposer が持ち、ここは現在の数を表示するだけ）
export default function StockDisposalNewView({
  stock,
  disposalReasons,
  data,
  errors,
  processing,
  onFieldChange,
  onSubmit,
}: {
  stock: DisposalStockInfo
  disposalReasons: DisposalReasonOption[]
  data: StockDisposalFormData
  errors: Partial<Record<keyof StockDisposalFormData, string | string[]>>
  processing: boolean
  onFieldChange: (field: keyof StockDisposalFormData, value: string | number) => void
  onSubmit: () => void
}) {
  const selectedReason = disposalReasons.find((r) => String(r.id) === data.disposal_reason_id)
  return (
    <div>
      <Title order={2} mb="lg">
        在庫廃棄
      </Title>
      <Paper
        component="form"
        onSubmit={(e: React.FormEvent) => {
          e.preventDefault()
          onSubmit()
        }}
        withBorder
        radius="md"
        p="lg"
        maw={600}
      >
        <Stack>
          <Text>{stock.product_label}</Text>
          <Text c="dimmed" size="sm">
            {stock.shelf_label}
          </Text>
          <Text c="dimmed" size="sm">
            ロット {stock.lot_number} / 賞味期限 {stock.expiry_date ?? 'なし'} / 在庫数{' '}
            {stock.quantity} 個（引当済み {stock.allocated_quantity} 個、期限切れ{' '}
            {stock.expired_quantity} 個）
          </Text>
          <NativeSelect
            label="廃棄理由"
            value={data.disposal_reason_id}
            onChange={(e) => onFieldChange('disposal_reason_id', e.target.value)}
            data={[
              { value: '', label: '選択してください' },
              ...disposalReasons.map((r) => ({ value: String(r.id), label: r.label })),
            ]}
            error={errText(errors.disposal_reason_id)}
          />
          <NumberInput
            label="廃棄数量"
            min={1}
            step={1}
            value={data.quantity}
            onChange={(value) => onFieldChange('quantity', Number(value))}
            error={errText(errors.quantity)}
            description={
              selectedReason?.expired
                ? `期限切れ理由では期限切れ数（${stock.expired_quantity} 個）まで廃棄できます`
                : `在庫数（${stock.quantity} 個）まで廃棄できます。引当済み分も廃棄でき、その場合は出庫時に在庫不足エラーになります`
            }
          />
          <Group mt="xs">
            <Button type="submit" loading={processing} color="red">
              廃棄する
            </Button>
            <Button component={Link} href="/stocks" variant="subtle" color="gray">
              一覧に戻る
            </Button>
          </Group>
        </Stack>
      </Paper>
    </div>
  )
}
