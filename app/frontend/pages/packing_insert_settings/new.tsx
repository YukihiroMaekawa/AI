import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import PackingInsertSettingForm from './form'
import type { PackingInsertSettingFormData, PackingInsertSettingFormOptions } from './form/types'

export default function PackingInsertSettingNew({
  packing_insert_setting,
  ...options
}: {
  packing_insert_setting: PackingInsertSettingFormData
} & PackingInsertSettingFormOptions) {
  return (
    <div>
      <Head title="同梱物設定登録" />
      <PageTitle mb="lg">同梱物設定登録</PageTitle>
      <PackingInsertSettingForm
        initial={packing_insert_setting}
        options={options}
        url="/packing_insert_settings"
        method="post"
        submitLabel="登録する"
      />
    </div>
  )
}
