import { Link } from '@inertiajs/react'
import { Button, Group } from '@mantine/core'
import PageTitle from '../../components/PageTitle'
import Pager from '../../components/Pager'
import CustomerProfileView from './show/CustomerProfileView'
import InquiryHistoryView from './show/InquiryHistoryView'
import OrderHistoryView from './show/OrderHistoryView'
import PointAdjustmentView from './show/PointAdjustmentView'
import PointHistoryView from './show/PointHistoryView'
import PointLotsView from './show/PointLotsView'
import type { CustomerDetail, PointAdjustmentForm } from './show/types'
import type { PendingPointAdjustmentRequest } from './show/types'
import type { Pagination } from '../../types'

export type {
  CustomerDetail,
  CustomerInquiry,
  CustomerOrder,
  PointAdjustmentForm,
  PointLot,
  PointTransaction,
} from './show/types'

// プレゼンテーションコンポーネント: セクションViewの組み立てだけを担当する
export default function CustomerShowView({
  customer,
  pendingRequests,
  pagination,
  onPageChange,
  adjustment,
  adjustmentError,
  adjustmentProcessing,
  onAdjustmentChange,
  onAdjustmentSubmit,
}: {
  customer: CustomerDetail
  pendingRequests: PendingPointAdjustmentRequest[]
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

      <CustomerProfileView customer={customer} />
      <PointLotsView customer={customer} />
      <OrderHistoryView customer={customer} />
      <InquiryHistoryView customer={customer} />
      <PointAdjustmentView
        pendingRequests={pendingRequests}
        adjustment={adjustment}
        error={adjustmentError}
        processing={adjustmentProcessing}
        onChange={onAdjustmentChange}
        onSubmit={onAdjustmentSubmit}
      />
      <PointHistoryView customer={customer} />
      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
