import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import DisposalReasonForm, { DisposalReasonFormData } from './form'

export default function DisposalReasonEdit({
  disposal_reason,
}: {
  disposal_reason: DisposalReasonFormData & { id: number }
}) {
  return (
    <div>
      <Head title="廃棄理由編集" />
      <PageTitle mb="lg">廃棄理由編集</PageTitle>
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
