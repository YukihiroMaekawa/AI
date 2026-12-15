import { Alert, Button, Paper, PasswordInput, Stack, Text, TextInput, Title } from '@mantine/core'

// プレゼンテーションコンポーネント: props とコールバックだけで描画する
export default function UserConfirmationShowView({
  email,
  valid,
  title,
  submitLabel,
  passwordLabel,
  codeTtlSeconds,
  notice,
  error,
  code,
  password,
  passwordConfirmation,
  processing,
  onCodeChange,
  onPasswordChange,
  onPasswordConfirmationChange,
  onSubmit,
  onResendCode,
}: {
  email: string | null
  valid: boolean
  title: string
  submitLabel: string
  passwordLabel: string
  codeTtlSeconds: number
  notice: string | null
  error?: string
  code: string
  password: string
  passwordConfirmation: string
  processing: boolean
  onCodeChange: (value: string) => void
  onPasswordChange: (value: string) => void
  onPasswordConfirmationChange: (value: string) => void
  onSubmit: () => void
  onResendCode: () => void
}) {
  return (
    <div style={{ maxWidth: 420, margin: '8vh auto 0' }}>
      <Paper
        component="form"
        onSubmit={(e: React.FormEvent) => {
          e.preventDefault()
          onSubmit()
        }}
        withBorder
        radius="md"
        p="xl"
      >
        <Stack>
          <div>
            <Title order={2}>{title}</Title>
            {valid && (
              <Text size="sm" c="dimmed" mt={4}>
                {email} へ6桁の確認コードを送りました。{codeTtlSeconds}
                秒以内にコードを入力し、パスワードを設定してください。
              </Text>
            )}
          </div>
          {notice && (
            <Alert color="teal" variant="light">
              {notice}
            </Alert>
          )}
          {error && (
            <Alert color="red" variant="light">
              {error}
            </Alert>
          )}
          {valid && (
            <>
              <TextInput
                label="確認コード"
                value={code}
                onChange={(e) => onCodeChange(e.target.value)}
                autoComplete="one-time-code"
                inputMode="numeric"
                autoFocus
              />
              <PasswordInput
                label={passwordLabel}
                value={password}
                onChange={(e) => onPasswordChange(e.target.value)}
                autoComplete="new-password"
              />
              <PasswordInput
                label={`${passwordLabel}（確認）`}
                value={passwordConfirmation}
                onChange={(e) => onPasswordConfirmationChange(e.target.value)}
                autoComplete="new-password"
              />
              <Button type="submit" loading={processing} fullWidth>
                {submitLabel}
              </Button>
              <Button type="button" variant="subtle" onClick={onResendCode}>
                確認コードを再送する
              </Button>
            </>
          )}
        </Stack>
      </Paper>
    </div>
  )
}
