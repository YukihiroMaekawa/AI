import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import DriverForm, { DriverFormData } from './form'

export default function DriversEdit({ driver }: { driver: DriverFormData & { id: number } }) {
  return (
    <div>
      <Head title="ドライバー編集" />
      <PageTitle mb="lg">ドライバー編集</PageTitle>
      <DriverForm
        initial={driver}
        url={`/drivers/${driver.id}`}
        method="patch"
        submitLabel="更新する"
      />
    </div>
  )
}
