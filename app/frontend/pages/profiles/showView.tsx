import { Button, PasswordInput, Stack, Text, TextInput, Title } from '@mantine/core'
import FormPaper from '../../components/FormPaper'

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function ProfileShowView({
  email,
  roleName,
  name,
  nameError,
  nameProcessing,
  onNameChange,
  onNameSubmit,
  currentPassword,
  currentPasswordError,
  passwordProcessing,
  onCurrentPasswordChange,
  onPasswordSubmit,
}: {
  email: string
  roleName: string
  name: string
  nameError?: string
  nameProcessing: boolean
  onNameChange: (value: string) => void
  onNameSubmit: () => void
  currentPassword: string
  currentPasswordError?: string
  passwordProcessing: boolean
  onCurrentPasswordChange: (value: string) => void
  onPasswordSubmit: () => void
}) {
  return (
    <Stack maw={560}>
      <FormPaper onSubmit={onNameSubmit}>
        <Stack>
          <Title order={3}>名前</Title>
          <Text size="sm" c="dimmed">
            メールアドレス: {email}（ロール: {roleName}）
          </Text>
          <TextInput
            label="名前"
            value={name}
            error={nameError}
            onChange={(e) => onNameChange(e.target.value)}
            autoComplete="name"
          />
          <Button type="submit" loading={nameProcessing}>
            名前を変更する
          </Button>
        </Stack>
      </FormPaper>
      <FormPaper onSubmit={onPasswordSubmit}>
        <Stack>
          <Title order={3}>パスワード再設定</Title>
          <Text size="sm" c="dimmed">
            現在のパスワードを入力すると、メールアドレスへ再設定リンクを送ります。
            リンクを開き、別メールで届く6桁の確認コードを入力して
            新しいパスワードを設定してください。
          </Text>
          <PasswordInput
            label="現在のパスワード"
            value={currentPassword}
            error={currentPasswordError}
            onChange={(e) => onCurrentPasswordChange(e.target.value)}
            autoComplete="current-password"
          />
          <Button type="submit" loading={passwordProcessing}>
            再設定リンクを送信する
          </Button>
        </Stack>
      </FormPaper>
    </Stack>
  )
}
