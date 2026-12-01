import { Head } from '@inertiajs/react'
import DisposalReasonForm, { DisposalReasonFormData } from './form'

export default function DisposalReasonNew({
  disposal_reason,
}: {
  disposal_reason: DisposalReasonFormData
}) {
  return (
    <div>
      <Head title="廃棄理由登録" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">廃棄理由登録</h1>
      <DisposalReasonForm
        initial={disposal_reason}
        url="/disposal_reasons"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
