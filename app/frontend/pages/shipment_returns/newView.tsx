import { Link } from '@inertiajs/react'
import { Alert, Button, Group, NativeSelect, Paper, Stack, Table, Text, Title } from '@mantine/core'
import { AlertCircle } from 'lucide-react'

export type ReturnBoxInfo = {
  id: number
  slip_number: string
  order_number: string
  order_numbers_label: string
  delivery_type_label: string
  recipient_name: string
  total_quantity: number
  lines: { product_label: string; quantity: number }[]
}

export type ReturnReasonOption = {
  id: number
  label: string
}

export type ShipmentReturnFormData = {
  return_reason_id: string
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画し、送信処理は持たない
// （返品可否の判定はサーバー側が持ち、ここは箱の中身と理由の選択肢を表示するだけ）
export default function ShipmentReturnNewView({
  box,
  returnReasons,
  data,
  baseError,
  processing,
  onFieldChange,
  onSubmit,
}: {
  box: ReturnBoxInfo
  returnReasons: ReturnReasonOption[]
  data: ShipmentReturnFormData
  baseError?: string
  processing: boolean
  onFieldChange: (field: keyof ShipmentReturnFormData, value: string) => void
  onSubmit: () => void
}) {
  return (
    <div>
      <Title order={2} mb="lg">
        返品登録
      </Title>

      {baseError && (
        <Alert color="red" icon={<AlertCircle size={16} />} mb="lg">
          {baseError}
        </Alert>
      )}

      <Text mb="xs">
        伝票番号 {box.slip_number}（注文番号 {box.order_numbers_label} / {box.delivery_type_label} /
        出荷先 {box.recipient_name}）
      </Text>
      <Text c="dimmed" size="sm" mb="lg">
        この箱の中身は全量が返品対象です。返品登録だけでは在庫は戻りません（箱と注文のステータスが返品済に変わります）。在庫へ戻す場合は、登録後に返品履歴から「在庫戻し」を行います。
      </Text>

      <Paper withBorder radius="md" mb="lg" style={{ overflow: 'hidden' }}>
        <Table striped>
          <Table.Thead>
            <Table.Tr>
              <Table.Th>商品</Table.Th>
              <Table.Th>数量</Table.Th>
            </Table.Tr>
          </Table.Thead>
          <Table.Tbody>
            {box.lines.map((line, i) => (
              <Table.Tr key={i}>
                <Table.Td>{line.product_label}</Table.Td>
                <Table.Td>{line.quantity}</Table.Td>
              </Table.Tr>
            ))}
          </Table.Tbody>
        </Table>
      </Paper>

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
          <NativeSelect
            label="返品理由"
            value={data.return_reason_id}
            onChange={(e) => onFieldChange('return_reason_id', e.target.value)}
            data={[
              { value: '', label: '選択してください' },
              ...returnReasons.map((r) => ({ value: String(r.id), label: r.label })),
            ]}
          />
          <Group mt="xs">
            <Button type="submit" loading={processing}>
              返品を登録する
            </Button>
            <Button component={Link} href="/shipments" variant="subtle" color="gray">
              出庫一覧に戻る
            </Button>
          </Group>
        </Stack>
      </Paper>
    </div>
  )
}
