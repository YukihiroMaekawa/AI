import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import RoleForm, { RoleFormData, ScreenGroup } from './form'

export default function RolesNew({
  role,
  screen_groups,
}: {
  role: RoleFormData
  screen_groups: ScreenGroup[]
}) {
  return (
    <div>
      <Head title="ロール登録" />
      <PageTitle mb="lg">ロール登録</PageTitle>
      <RoleForm
        initial={role}
        url="/roles"
        method="post"
        submitLabel="登録する"
        screenGroups={screen_groups}
        editable
      />
    </div>
  )
}
