import { Alert, Stack, Text } from '@mantine/core'
import { CircleCheck, TriangleAlert } from 'lucide-react'

export type BulkResult = {
  succeeded: string[]
  failed: { order_number: string; reason: string }[]
  notice?: string | null
}

// 一括・個別操作の処理結果表示（引当・箱割りで共用）。
// 成功と失敗が混ざる場合も両方を表示し、失敗があれば警告色にする
export default function BulkResultAlert({
  result,
  successLabel,
}: {
  result: BulkResult
  successLabel: string
}) {
  const hasFailed = result.failed.length > 0
  return (
    <Alert
      color={hasFailed ? 'yellow' : 'teal'}
      icon={hasFailed ? <TriangleAlert size={16} /> : <CircleCheck size={16} />}
      title={hasFailed ? '処理結果' : '完了しました'}
      mb="lg"
    >
      <Stack gap={2}>
        {result.notice && <Text size="sm">{result.notice}</Text>}
        {result.succeeded.length > 0 && (
          <Text size="sm">
            {successLabel}: {result.succeeded.join(', ')}
          </Text>
        )}
        {result.failed.map((failure) => (
          <Text size="sm" key={failure.order_number}>
            {failure.order_number}: {failure.reason}
          </Text>
        ))}
      </Stack>
    </Alert>
  )
}
