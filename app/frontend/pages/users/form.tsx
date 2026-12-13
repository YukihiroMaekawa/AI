import { useMasterForm } from '../../lib/useMasterForm'
import UserFormView, { UserFormData } from './formView'
import type { LabeledOption } from '../../types'

export type { UserFormData } from './formView'

// コンテナコンポーネント: useForm による状態と送信を担当する
export default function UserForm({
  initial,
  url,
  method,
  submitLabel,
  roles,
  passwordRequired,
}: {
  initial: UserFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  roles: LabeledOption[]
  passwordRequired: boolean
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <UserFormView
      data={data}
      errors={errors}
      processing={processing}
      submitLabel={submitLabel}
      roles={roles}
      passwordRequired={passwordRequired}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
