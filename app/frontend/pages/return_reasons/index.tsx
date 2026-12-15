import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import ReturnReasonsIndexView, { ReturnReason, ReturnReasonFilters } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function ReturnReasonsIndex({
  return_reasons,
  pagination,
  filters,
}: {
  return_reasons: ReturnReason[]
  pagination: Pagination
  filters: ReturnReasonFilters
}) {
  const permissions = useScreenPermissions('return_reasons')
  const { form, setForm, search, movePage } = useListSearch('/return_reasons', filters)

  const destroy = (reason: ReturnReason) => {
    confirmAction(`返品理由「${reason.name}」を削除しますか？`, () =>
      router.delete(`/return_reasons/${reason.id}`),
    )
  }

  return (
    <>
      <Head title="返品理由マスター" />
      <ReturnReasonsIndexView
        permissions={permissions}
        returnReasons={return_reasons}
        pagination={pagination}
        form={form}
        onFormChange={setForm}
        onSearch={search}
        onDelete={destroy}
        onPageChange={movePage}
      />
    </>
  )
}
