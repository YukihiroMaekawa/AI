import { Head } from '@inertiajs/react'
import ReturnReasonForm, { ReturnReasonFormData } from './form'

export default function ReturnReasonNew({
  return_reason,
}: {
  return_reason: ReturnReasonFormData
}) {
  return (
    <div>
      <Head title="返品理由登録" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">返品理由登録</h1>
      <ReturnReasonForm
        initial={return_reason}
        url="/return_reasons"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
