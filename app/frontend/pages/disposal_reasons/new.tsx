import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import DisposalReasonForm, { DisposalReasonFormData } from './form'

export default function DisposalReasonNew({
  disposal_reason,
}: {
  disposal_reason: DisposalReasonFormData
}) {
  return (
    <div>
      <Head title="廃棄理由登録" />
      <PageTitle mb="lg">廃棄理由登録</PageTitle>
      <DisposalReasonForm
        initial={disposal_reason}
        url="/disposal_reasons"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
