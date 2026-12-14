import { Head, useForm, usePage } from '@inertiajs/react'
import { Alert, Button, Paper, PasswordInput, Stack, Text, TextInput, Title } from '@mantine/core'
import { errText } from '../../lib/format'

// ログイン画面。認証判定はサーバー側で行い、ここは入力と送信だけを持つ
export default function SessionsNew() {
  const { errors: pageErrors } = usePage().props as {
    errors?: Record<string, string | string[]>
  }
  const { data, setData, post, processing, errors } = useForm({ email: '', password: '' })
  const baseError =
    errText((errors as Record<string, string | string[]>).base) ?? errText(pageErrors?.base)

  return (
    <div style={{ maxWidth: 420, margin: '8vh auto 0' }}>
      <Head title="ログイン" />
      <Paper
        component="form"
        onSubmit={(e: React.FormEvent) => {
          e.preventDefault()
          post('/login')
        }}
        withBorder
        radius="md"
        p="xl"
      >
        <Stack>
          <div>
            <Title order={2}>倉庫管理システム</Title>
            <Text size="sm" c="dimmed" mt={4}>
              メールアドレスとパスワードを入力してください
            </Text>
          </div>
          {baseError && (
            <Alert color="red" variant="light">
              {baseError}
            </Alert>
          )}
          <TextInput
            label="メールアドレス"
            value={data.email}
            onChange={(e) => setData('email', e.target.value)}
            autoComplete="email"
            autoFocus
          />
          <PasswordInput
            label="パスワード"
            value={data.password}
            onChange={(e) => setData('password', e.target.value)}
            autoComplete="current-password"
          />
          <Button type="submit" loading={processing} fullWidth>
            ログイン
          </Button>
        </Stack>
      </Paper>
    </div>
  )
}
