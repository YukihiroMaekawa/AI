import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import type { Pagination } from '../../types'
import StockPlacementSuggestionsIndexView, { type StockPlacementSuggestionRow } from './indexView'

export default function StockPlacementSuggestionsIndex({
  period_days,
  period_options,
  rows,
  pagination,
}: {
  period_days: number
  period_options: number[]
  rows: StockPlacementSuggestionRow[]
  pagination: Pagination
}) {
  const [processingId, setProcessingId] = useState<number | null>(null)
  const permissions = useScreenPermissions('stock_placement_suggestions')

  return (
    <>
      <Head title="在庫配置提案" />
      <StockPlacementSuggestionsIndexView
        periodDays={period_days}
        periodOptions={period_options}
        rows={rows}
        pagination={pagination}
        canUpdate={permissions.update}
        processingId={processingId}
        onChangePeriod={(value) =>
          router.get(
            '/stock_placement_suggestions',
            { period_days: value, page: 1 },
            { preserveState: true, replace: true },
          )
        }
        onPageChange={(page) =>
          router.get(
            '/stock_placement_suggestions',
            { period_days, page },
            { preserveState: true, replace: true },
          )
        }
        onApply={(row) => {
          if (
            !window.confirm(
              `${row.sku}を${row.source_shelf_label}から${row.destination_shelf_label}へ${row.quantity}個移動します。よろしいですか？`,
            )
          ) {
            return
          }

          router.post(
            '/stock_placement_suggestions',
            {
              source_stock_id: row.source_stock_id,
              destination_shelf_id: row.destination_shelf_id,
              quantity: row.quantity,
              period_days,
            },
            {
              onStart: () => setProcessingId(row.source_stock_id),
              onFinish: () => setProcessingId(null),
            },
          )
        }}
      />
    </>
  )
}
