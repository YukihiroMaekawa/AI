import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import PackingInsertSettingForm from './form'
import type { PackingInsertSettingFormData, PackingInsertSettingFormOptions } from './form/types'

export default function PackingInsertSettingEdit({
  packing_insert_setting,
  ...options
}: {
  packing_insert_setting: PackingInsertSettingFormData & { id: number }
} & PackingInsertSettingFormOptions) {
  return (
    <div>
      <Head title="同梱物設定編集" />
      <PageTitle mb="lg">同梱物設定編集</PageTitle>
      <PackingInsertSettingForm
        initial={packing_insert_setting}
        options={options}
        url={`/packing_insert_settings/${packing_insert_setting.id}`}
        method="patch"
        submitLabel="更新する"
      />
    </div>
  )
}
