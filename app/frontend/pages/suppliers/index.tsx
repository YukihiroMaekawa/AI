import { useState } from 'react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import { Head, router } from '@inertiajs/react'
import SuppliersIndexView, { PaymentDestination, Supplier, SupplierFilters } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function SuppliersIndex({
  suppliers,
  pagination,
  filters,
  payment_test_amount,
}: {
  suppliers: Supplier[]
  pagination: Pagination
  filters: SupplierFilters
  payment_test_amount: number
}) {
  const permissions = useScreenPermissions('suppliers')
  const { form, setForm, search, movePage } = useListSearch('/suppliers', filters)
  // 支払いテスト送信中の支払い先（連打防止にボタンを無効化する）
  const [sendingDestinationId, setSendingDestinationId] = useState<number | null>(null)

  const paymentTest = (supplier: Supplier, destination: PaymentDestination) => {
    confirmAction(
      `仕入先「${supplier.name}」の支払い先（${destination.label}）へ${payment_test_amount} ${destination.currency}を送金しますか？`,
      () => {
        setSendingDestinationId(destination.id)
        router.post(
          `/suppliers/${supplier.id}/payment_destinations/${destination.id}/payment_test`,
          {},
          { onFinish: () => setSendingDestinationId(null) },
        )
      },
    )
  }

  const destroy = (supplier: Supplier) => {
    confirmAction(`仕入先「${supplier.name}」を削除しますか？`, () =>
      router.delete(`/suppliers/${supplier.id}`),
    )
  }

  return (
    <>
      <Head title="仕入先マスター" />
      <SuppliersIndexView
        permissions={permissions}
        suppliers={suppliers}
        pagination={pagination}
        form={form}
        sendingDestinationId={sendingDestinationId}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPaymentTest={paymentTest}
        onPageChange={movePage}
      />
    </>
  )
}
