import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import CustomerForm, { CustomerFormData } from './form'

export default function CustomerNew({ customer }: { customer: CustomerFormData }) {
  return (
    <div>
      <Head title="顧客登録" />
      <PageTitle mb="lg">顧客登録</PageTitle>
      <CustomerForm initial={customer} url="/customers" method="post" submitLabel="登録する" />
    </div>
  )
}
