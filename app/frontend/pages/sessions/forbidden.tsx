import { Head, Link } from '@inertiajs/react'
import { Button, Paper, Stack, Text, Title } from '@mantine/core'

// 権限が無い画面・操作を開いたときの403画面
export default function SessionsForbidden({
  screen_label,
  operation_label,
}: {
  screen_label: string | null
  operation_label: string | null
}) {
  const target =
    screen_label && operation_label
      ? `「${screen_label}」画面の${operation_label}権限`
      : 'この画面へのアクセス権限'
  return (
    <div style={{ maxWidth: 520, margin: '8vh auto 0' }}>
      <Head title="アクセス権限がありません" />
      <Paper withBorder radius="md" p="xl">
        <Stack>
          <Title order={3}>アクセス権限がありません</Title>
          <Text size="sm" c="dimmed">
            {`${target}がありません。必要な場合は管理者にロール権限の変更を依頼してください。`}
          </Text>
          <Button component={Link} href="/" variant="light">
            トップに戻る
          </Button>
        </Stack>
      </Paper>
    </div>
  )
}
