import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import AreaForm, { AreaFormData } from './form'

export default function AreaEdit({ area }: { area: AreaFormData & { id: number } }) {
  return (
    <div>
      <Head title="エリア編集" />
      <PageTitle mb="lg">エリア編集</PageTitle>
      <AreaForm initial={area} url={`/areas/${area.id}`} method="patch" submitLabel="更新する" />
    </div>
  )
}
