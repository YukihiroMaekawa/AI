import { Button, Card, Group, NativeSelect, Stack, Table, Text } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption } from '../../types'

type SuggestionRow = {
  sku: string
  product_name: string
  forecast_demand: number
  allocatable_stock: number
  order_quantity: number
  unit_price: number | null
  tax_rate: number
}

export type SuggestionGroup = {
  supplier_id: number
  supplier_label: string
  rows: SuggestionRow[]
}

function ExcludedRows({
  title,
  description,
  rows,
}: {
  title: string
  description: string
  rows: { sku: string; product_name: string }[]
}) {
  if (rows.length === 0) return null

  return (
    <Card withBorder radius="lg" padding="lg">
      <Text fw={600}>{title}</Text>
      <Text c="dimmed" size="sm" mb="sm">
        {description}
      </Text>
      <Table>
        <Table.Thead>
          <Table.Tr>
            <Table.Th>SKU</Table.Th>
            <Table.Th>商品名</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {rows.map((row) => (
            <Table.Tr key={row.sku}>
              <Table.Td>{row.sku}</Table.Td>
              <Table.Td>{row.product_name}</Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </Table>
    </Card>
  )
}

export default function PurchaseOrderSuggestionsIndexView({
  periodDays,
  periodOptions,
  warehouseId,
  warehouses,
  groups,
  noHistoryRows,
  noSupplierRows,
  processing,
  onChangePeriod,
  onChangeWarehouse,
  onCreateDraft,
}: {
  periodDays: number
  periodOptions: { value: number; label: string }[]
  warehouseId: string
  warehouses: LabeledOption[]
  groups: SuggestionGroup[]
  noHistoryRows: { sku: string; product_name: string }[]
  noSupplierRows: { sku: string; product_name: string }[]
  processing: boolean
  onChangePeriod: (value: string) => void
  onChangeWarehouse: (value: string) => void
  onCreateDraft: (supplierId: number) => void
}) {
  return (
    <Stack>
      <PageTitle>発注提案</PageTitle>
      <Text c="dimmed" size="sm">
        直近28日間の売上実績と引当可能在庫から推奨数量を算出します。仕入先ごとに内容を確認し、下書き発注を登録してください。
      </Text>
      <Group>
        <NativeSelect
          label="予測期間"
          value={periodDays}
          onChange={(event) => onChangePeriod(event.currentTarget.value)}
          data={periodOptions.map((option) => ({
            value: String(option.value),
            label: option.label,
          }))}
        />
        <NativeSelect
          label="納品先倉庫"
          value={warehouseId}
          onChange={(event) => onChangeWarehouse(event.currentTarget.value)}
          data={selectOptions(warehouses, '選択してください')}
        />
        <Text size="sm" c="dimmed">
          発注日は本日、納品希望日は7日後で登録します
        </Text>
      </Group>

      {groups.length === 0 && (
        <Card withBorder radius="lg" padding="lg">
          <Text c="dimmed">発注対象のある商品はありません</Text>
        </Card>
      )}

      {groups.map((group) => (
        <Card key={group.supplier_id} withBorder radius="lg" padding="lg">
          <Group justify="space-between" mb="sm">
            <Text fw={600}>{group.supplier_label}</Text>
            <Button
              loading={processing}
              disabled={!warehouseId || processing}
              onClick={() => onCreateDraft(group.supplier_id)}
            >
              この内容で下書き発注を登録
            </Button>
          </Group>
          <Table>
            <Table.Thead>
              <Table.Tr>
                <Table.Th>SKU</Table.Th>
                <Table.Th>商品名</Table.Th>
                <Table.Th>予測需要</Table.Th>
                <Table.Th>引当可能数</Table.Th>
                <Table.Th>推奨発注数</Table.Th>
                <Table.Th>税抜単価</Table.Th>
              </Table.Tr>
            </Table.Thead>
            <Table.Tbody>
              {group.rows.map((row) => (
                <Table.Tr key={row.sku}>
                  <Table.Td>{row.sku}</Table.Td>
                  <Table.Td>{row.product_name}</Table.Td>
                  <Table.Td>{row.forecast_demand}個</Table.Td>
                  <Table.Td>{row.allocatable_stock}個</Table.Td>
                  <Table.Td>{row.order_quantity}個</Table.Td>
                  <Table.Td>
                    {row.unit_price === null
                      ? '未設定（0円で登録）'
                      : `${row.unit_price.toLocaleString()}円`}
                  </Table.Td>
                </Table.Tr>
              ))}
            </Table.Tbody>
          </Table>
        </Card>
      ))}

      <ExcludedRows
        title="実績なし（対象外）"
        description="直近28日間に売上実績がないSKUは、発注提案の計算対象外です。"
        rows={noHistoryRows}
      />
      <ExcludedRows
        title="仕入先未設定（対象外）"
        description="発注提案に含めるには、商品戸籍に既定仕入先を設定してください。"
        rows={noSupplierRows}
      />
    </Stack>
  )
}
