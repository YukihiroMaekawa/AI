import { NativeSelect, PasswordInput, Stack, Switch, Text, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import type { LabeledOption } from '../../types'

export type UserFormData = {
  email: string
  name: string
  role_id: number | null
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
  showPassword,
  onFieldChange,
  onSubmit,
}: {
  data: UserFormData
  errors: Partial<Record<keyof UserFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  roles: LabeledOption[]
  showPassword: boolean
  onFieldChange: (field: keyof UserFormData, value: string | number | boolean | null) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={600}>
      <Stack>
        <TextInput
          label="メールアドレス"
          value={data.email}
          onChange={(e) => onFieldChange('email', e.target.value)}
          error={errText(errors.email)}
        />
        <TextInput
          label="名前"
          value={data.name}
          onChange={(e) => onFieldChange('name', e.target.value)}
          error={errText(errors.name)}
        />
        <NativeSelect
          label="ロール"
          value={data.role_id == null ? '' : String(data.role_id)}
          onChange={(e) =>
            onFieldChange('role_id', e.target.value === '' ? null : Number(e.target.value))
          }
          data={[
            { value: '', label: '選択してください' },
            ...roles.map((role) => ({ value: String(role.id), label: role.label })),
          ]}
          error={errText(errors.role_id)}
        />
        <Switch
          label="有効（無効にするとログインできません）"
          checked={data.active}
          onChange={(e) => onFieldChange('active', e.currentTarget.checked)}
        />
        {showPassword ? (
          <>
            <PasswordInput
              label="パスワード（変更する場合のみ入力）"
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
            <Text size="xs" c="dimmed">
              パスワードを空欄のまま更新すると、現在のパスワードは変わりません。
            </Text>
          </>
        ) : (
          <Text size="xs" c="dimmed">
            登録すると認証リンクがメールで送られます。本人が認証リンクと確認コードで
            パスワードを設定するとログインできるようになります。
          </Text>
        )}
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/users" />
      </Stack>
    </FormPaper>
  )
}
