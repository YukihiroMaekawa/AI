import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import CustomerForm, { CustomerFormData } from './form'

export default function CustomerEdit({
  customer,
}: {
  customer: CustomerFormData & { id: number }
}) {
  return (
    <div>
      <Head title="顧客編集" />
      <PageTitle mb="lg">顧客編集</PageTitle>
      <CustomerForm
        initial={customer}
        url={`/customers/${customer.id}`}
        method="patch"
        submitLabel="更新する"
        codeReadOnly
      />
    </div>
  )
}
