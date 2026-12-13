import { Link } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import {
  Alert,
  Button,
  Group,
  NativeSelect,
  NumberInput,
  Paper,
  Stack,
  Text,
  Title,
} from '@mantine/core'
import { AlertCircle } from 'lucide-react'
import { selectOptions } from '../../lib/selectOptions'
import type { LabeledOption } from '../../types'

export type CascadeSelection = {
  warehouse_id: number | null
  location_id: number | null
  shelf_id: number | null
  locations: LabeledOption[]
  shelves: LabeledOption[]
}

export type SourceStockInfo = {
  id: number
  product_label: string
  warehouse_label: string
  shelf_label: string
  quantity: number
  allocated_quantity: number
  transferable_quantity: number
}

export type SourceSelection = CascadeSelection & {
  stock_id: number | null
  stocks: LabeledOption[]
  stock: SourceStockInfo | null
}

export type DestinationSelection = CascadeSelection

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、状態や通信は持たない。
// 選択肢の絞り込みと移動可能量の算出はサーバー側が行い、ここは表示だけを行う
export default function StockTransferNewView({
  warehouses,
  source,
  destination,
  quantity,
  baseError,
  canSubmit,
  onSourceChange,
  onDestinationChange,
  onQuantityChange,
  onSubmit,
}: {
  warehouses: LabeledOption[]
  source: SourceSelection
  destination: DestinationSelection
  quantity: number | string
  baseError?: string
  canSubmit: boolean
  onSourceChange: (
    field: 'warehouse_id' | 'location_id' | 'shelf_id' | 'stock_id',
    value: string,
  ) => void
  onDestinationChange: (field: 'warehouse_id' | 'location_id' | 'shelf_id', value: string) => void
  onQuantityChange: (value: number | string) => void
  onSubmit: () => void
}) {
  return (
    <div>
      <PageTitle mb="lg">在庫移動</PageTitle>

      {baseError && (
        <Alert color="red" icon={<AlertCircle size={16} />} mb="lg">
          {baseError}
        </Alert>
      )}

      <Paper withBorder radius="md" p="lg" mb="lg" maw={720}>
        <Title order={4} mb="md">
          移動元
        </Title>
        <Stack>
          <NativeSelect
            label="移動元の倉庫"
            value={source.warehouse_id ?? ''}
            onChange={(e) => onSourceChange('warehouse_id', e.target.value)}
            data={selectOptions(warehouses, '選択してください')}
          />
          <NativeSelect
            label="移動元のロケーション"
            value={source.location_id ?? ''}
            onChange={(e) => onSourceChange('location_id', e.target.value)}
            data={selectOptions(source.locations, '選択してください')}
            disabled={source.warehouse_id == null}
          />
          <NativeSelect
            label="移動元の棚"
            value={source.shelf_id ?? ''}
            onChange={(e) => onSourceChange('shelf_id', e.target.value)}
            data={selectOptions(source.shelves, '選択してください')}
            disabled={source.location_id == null}
          />
          <NativeSelect
            label="移動元の在庫"
            value={source.stock_id ?? ''}
            onChange={(e) => onSourceChange('stock_id', e.target.value)}
            data={selectOptions(source.stocks, '選択してください')}
            disabled={source.shelf_id == null}
          />
          {source.stock && (
            <Text size="sm">
              {source.stock.product_label} / {source.stock.warehouse_label} /{' '}
              {source.stock.shelf_label}
              <Text span c="dimmed" ml="sm">
                在庫 {source.stock.quantity} / 引当済 {source.stock.allocated_quantity} / 移動可能{' '}
                {source.stock.transferable_quantity}
              </Text>
            </Text>
          )}
        </Stack>
      </Paper>

      <Paper withBorder radius="md" p="lg" mb="lg" maw={720}>
        <Title order={4} mb="md">
          移動先
        </Title>
        <Stack>
          <NativeSelect
            label="移動先の倉庫"
            value={destination.warehouse_id ?? ''}
            onChange={(e) => onDestinationChange('warehouse_id', e.target.value)}
            data={selectOptions(warehouses, '選択してください')}
          />
          <NativeSelect
            label="移動先のロケーション"
            value={destination.location_id ?? ''}
            onChange={(e) => onDestinationChange('location_id', e.target.value)}
            data={selectOptions(destination.locations, '選択してください')}
            disabled={destination.warehouse_id == null}
          />
          <NativeSelect
            label="移動先の棚"
            value={destination.shelf_id ?? ''}
            onChange={(e) => onDestinationChange('shelf_id', e.target.value)}
            data={selectOptions(destination.shelves, '選択してください')}
            disabled={destination.location_id == null}
          />
          <NumberInput
            label="移動数量"
            min={1}
            step={1}
            value={quantity}
            onChange={onQuantityChange}
          />
        </Stack>
      </Paper>

      <Group>
        <Button onClick={onSubmit} disabled={!canSubmit}>
          移動する
        </Button>
        <Button component={Link} href="/stocks" variant="subtle" color="gray">
          在庫一覧に戻る
        </Button>
      </Group>
    </div>
  )
}
