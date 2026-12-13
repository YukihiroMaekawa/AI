import { Head, Link } from '@inertiajs/react'
import { Button, Paper, Stack, Text, Title } from '@mantine/core'

// アクセス権限が無い画面を開いたときの403画面
export default function SessionsForbidden({ screen_label }: { screen_label: string | null }) {
  return (
    <div style={{ maxWidth: 520, margin: '8vh auto 0' }}>
      <Head title="アクセス権限がありません" />
      <Paper withBorder radius="md" p="xl">
        <Stack>
          <Title order={3}>アクセス権限がありません</Title>
          <Text size="sm" c="dimmed">
            {screen_label
              ? `「${screen_label}」画面へのアクセス権限がありません。必要な場合は管理者にロール権限の変更を依頼してください。`
              : 'この画面へのアクセス権限がありません。必要な場合は管理者にロール権限の変更を依頼してください。'}
          </Text>
          <Button component={Link} href="/" variant="light">
            トップに戻る
          </Button>
        </Stack>
      </Paper>
    </div>
  )
}
