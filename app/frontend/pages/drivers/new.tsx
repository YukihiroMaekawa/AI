import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import DriverForm, { DriverFormData } from './form'

export default function DriversNew({ driver }: { driver: DriverFormData }) {
  return (
    <div>
      <Head title="ドライバー登録" />
      <PageTitle mb="lg">ドライバー登録</PageTitle>
      <DriverForm initial={driver} url="/drivers" method="post" submitLabel="登録する" />
    </div>
  )
}
