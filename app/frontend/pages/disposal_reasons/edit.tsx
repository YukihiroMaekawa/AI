import { Head } from '@inertiajs/react'
import DisposalReasonForm, { DisposalReasonFormData } from './form'

export default function DisposalReasonEdit({
  disposal_reason,
}: {
  disposal_reason: DisposalReasonFormData & { id: number }
}) {
  return (
    <div>
      <Head title="廃棄理由編集" />
      <h1 className="mb-6 text-2xl font-bold tracking-tight text-slate-900">廃棄理由編集</h1>
      <DisposalReasonForm
        initial={disposal_reason}
        url={`/disposal_reasons/${disposal_reason.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
