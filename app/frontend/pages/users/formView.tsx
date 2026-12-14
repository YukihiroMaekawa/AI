import { NativeSelect, PasswordInput, Stack, Switch, Text, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import type { LabeledOption } from '../../types'

export type UserFormData = {
  login_id: string
  name: string
  role_id: number
  active: boolean
  password: string
  password_confirmation: string
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画する
export default function UserFormView({
  data,
  errors,
  processing,
  submitLabel,
  roles,
  passwordRequired,
  onFieldChange,
  onSubmit,
}: {
  data: UserFormData
  errors: Partial<Record<keyof UserFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  roles: LabeledOption[]
  passwordRequired: boolean
  onFieldChange: (field: keyof UserFormData, value: string | number | boolean) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={600}>
      <Stack>
        <TextInput
          label="ログインID"
          value={data.login_id}
          onChange={(e) => onFieldChange('login_id', e.target.value)}
          error={errText(errors.login_id)}
        />
        <TextInput
          label="名前"
          value={data.name}
          onChange={(e) => onFieldChange('name', e.target.value)}
          error={errText(errors.name)}
        />
        <NativeSelect
          label="ロール"
          value={String(data.role_id)}
          onChange={(e) => onFieldChange('role_id', Number(e.target.value))}
          data={roles.map((role) => ({ value: String(role.id), label: role.label }))}
          error={errText(errors.role_id)}
        />
        <Switch
          label="有効（無効にするとログインできません）"
          checked={data.active}
          onChange={(e) => onFieldChange('active', e.currentTarget.checked)}
        />
        <PasswordInput
          label={passwordRequired ? 'パスワード' : 'パスワード（変更する場合のみ入力）'}
          value={data.password}
          onChange={(e) => onFieldChange('password', e.target.value)}
          error={errText(errors.password)}
          autoComplete="new-password"
        />
        <PasswordInput
          label="パスワード（確認）"
          value={data.password_confirmation}
          onChange={(e) => onFieldChange('password_confirmation', e.target.value)}
          error={errText(errors.password_confirmation)}
          autoComplete="new-password"
        />
        {!passwordRequired && (
          <Text size="xs" c="dimmed">
            パスワードを空欄のまま更新すると、現在のパスワードは変わりません。
          </Text>
        )}
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/users" />
      </Stack>
    </FormPaper>
  )
}
