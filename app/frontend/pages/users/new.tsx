import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import UserForm from './form'
import type { LabeledOption } from '../../types'

export default function UsersNew({
  user,
  roles,
}: {
  user: { email: string; name: string; role_id: number | null; active: boolean }
  roles: LabeledOption[]
}) {
  return (
    <div>
      <Head title="ユーザー登録" />
      <PageTitle mb="lg">ユーザー登録</PageTitle>
      <UserForm
        initial={{ ...user, password: '', password_confirmation: '' }}
        url="/users"
        method="post"
        submitLabel="登録する"
        roles={roles}
        showPassword={false}
      />
    </div>
  )
}
