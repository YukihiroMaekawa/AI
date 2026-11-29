import { Button, Group, Text } from '@mantine/core'

export type Pagination = { page: number; total_pages: number; total_count: number }

// 一覧画面共通のページャ（件数表示＋前へ/次へ）
export default function Pager({
  pagination,
  onPageChange,
}: {
  pagination: Pagination
  onPageChange: (page: number) => void
}) {
  return (
    <Group mt="md" gap="sm">
      <Text size="sm" c="dimmed">
        全{pagination.total_count}件 / {pagination.page}ページ目（全{pagination.total_pages}ページ）
      </Text>
      <Button
        size="xs"
        variant="subtle"
        disabled={pagination.page <= 1}
        onClick={() => onPageChange(pagination.page - 1)}
      >
        前へ
      </Button>
      <Button
        size="xs"
        variant="subtle"
        disabled={pagination.page >= pagination.total_pages}
        onClick={() => onPageChange(pagination.page + 1)}
      >
        次へ
      </Button>
    </Group>
  )
}
