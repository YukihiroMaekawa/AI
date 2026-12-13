import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import ReturnReasonForm, { ReturnReasonFormData } from './form'

export default function ReturnReasonEdit({
  return_reason,
}: {
  return_reason: ReturnReasonFormData & { id: number }
}) {
  return (
    <div>
      <Head title="返品理由編集" />
      <PageTitle mb="lg">返品理由編集</PageTitle>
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
