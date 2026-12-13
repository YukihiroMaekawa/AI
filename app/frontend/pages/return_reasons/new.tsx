import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import ReturnReasonForm, { ReturnReasonFormData } from './form'

export default function ReturnReasonNew({
  return_reason,
}: {
  return_reason: ReturnReasonFormData
}) {
  return (
    <div>
      <Head title="返品理由登録" />
      <PageTitle mb="lg">返品理由登録</PageTitle>
      <ReturnReasonForm
        initial={return_reason}
        url="/return_reasons"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
