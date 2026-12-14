import { Head, router } from '@inertiajs/react'
import SuppliersIndexView, { Supplier, SupplierFilters } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function SuppliersIndex({
  suppliers,
  pagination,
  filters,
}: {
  suppliers: Supplier[]
  pagination: Pagination
  filters: SupplierFilters
}) {
  const { form, setForm, search, movePage } = useListSearch('/suppliers', filters)

  const paymentTest = (supplier: Supplier) => {
    confirmAction(`仕入先「${supplier.name}」へTRONテストネットで1 USDTを送金しますか？`, () =>
      router.post(`/suppliers/${supplier.id}/payment_test`),
    )
  }

  const usdcPaymentTest = (supplier: Supplier) => {
    confirmAction(`仕入先「${supplier.name}」へSolana devnetで1 USDCを送金しますか？`, () =>
      router.post(`/suppliers/${supplier.id}/usdc_payment_test`),
    )
  }

  const ethereumPaymentTest = (supplier: Supplier, token: 'USDT' | 'USDC') => {
    confirmAction(
      `仕入先「${supplier.name}」へSepoliaテストネットで1 ${token}を送金しますか？`,
      () => router.post(`/suppliers/${supplier.id}/ethereum_${token.toLowerCase()}_payment_test`),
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
        suppliers={suppliers}
        pagination={pagination}
        form={form}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPaymentTest={paymentTest}
        onEthereumPaymentTest={ethereumPaymentTest}
        onUsdcPaymentTest={usdcPaymentTest}
        onPageChange={movePage}
      />
    </>
  )
}
