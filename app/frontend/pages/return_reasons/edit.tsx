import { Head } from '@inertiajs/react'
import ReturnReasonForm, { ReturnReasonFormData } from './form'

export default function ReturnReasonEdit({
  return_reason,
}: {
  return_reason: ReturnReasonFormData & { id: number }
}) {
  return (
    <div>
      <Head title="返品理由編集" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">返品理由編集</h1>
      <ReturnReasonForm
        initial={return_reason}
        url={`/return_reasons/${return_reason.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
