import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import AreaForm, { AreaFormData } from './form'

export default function AreaNew({ area }: { area: AreaFormData }) {
  return (
    <div>
      <Head title="エリア登録" />
      <PageTitle mb="lg">エリア登録</PageTitle>
      <AreaForm initial={area} url="/areas" method="post" submitLabel="登録する" />
    </div>
  )
}
