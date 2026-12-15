import { Head, router } from '@inertiajs/react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import DisposalReasonsIndexView, { DisposalReason, DisposalReasonFilters } from './indexView'
import { confirmAction } from '../../lib/confirm'
import { useListSearch } from '../../lib/useListSearch'
import type { Pagination } from '../../types'

// コンテナコンポーネント: 状態と通信（検索・削除・ページ移動）を担当し、描画は View に委ねる
export default function DisposalReasonsIndex({
  disposal_reasons,
  pagination,
  filters,
}: {
  disposal_reasons: DisposalReason[]
  pagination: Pagination
  filters: DisposalReasonFilters
}) {
  const permissions = useScreenPermissions('disposal_reasons')
  const { form, setForm, search, movePage } = useListSearch('/disposal_reasons', filters)

  const destroy = (reason: DisposalReason) => {
    confirmAction(`廃棄理由「${reason.name}」を削除しますか？`, () =>
      router.delete(`/disposal_reasons/${reason.id}`),
    )
  }

  return (
    <>
      <Head title="廃棄理由マスター" />
      <DisposalReasonsIndexView
        permissions={permissions}
        disposalReasons={disposal_reasons}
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
