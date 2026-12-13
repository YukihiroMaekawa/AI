import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import InquiryForm, { InquiryFormData } from './form'
import type { Inquiry } from './indexView'
import type { ValueOption } from '../../types'

export default function InquiryEdit({
  inquiry,
  categories,
}: {
  inquiry: Inquiry
  categories: ValueOption[]
}) {
  const initial: InquiryFormData = {
    subject: inquiry.subject,
    customer_name: inquiry.customer_name,
    customer_contact: inquiry.customer_contact ?? '',
    category: inquiry.category,
    related_order_number: inquiry.related_order_number,
    body: '',
  }

  return (
    <div>
      <Head title="問い合わせ編集" />
      <PageTitle mb="lg">問い合わせ編集</PageTitle>
      <InquiryForm
        initial={initial}
        categories={categories}
        showBody={false}
        url={`/inquiries/${inquiry.id}`}
        method="patch"
        submitLabel="更新する"
        backHref={`/inquiries/${inquiry.id}`}
      />
    </div>
  )
}
