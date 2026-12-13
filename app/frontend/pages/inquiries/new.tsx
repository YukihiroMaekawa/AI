import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import InquiryForm, { InquiryFormData } from './form'

export default function InquiryNew({
  inquiry,
  categories,
}: {
  inquiry: InquiryFormData
  categories: { value: string; label: string }[]
}) {
  return (
    <div>
      <Head title="問い合わせ登録" />
      <PageTitle mb="lg">問い合わせ登録</PageTitle>
      <InquiryForm
        initial={inquiry}
        categories={categories}
        showBody
        url="/inquiries"
        method="post"
        submitLabel="登録する"
        backHref="/inquiries"
      />
    </div>
  )
}
