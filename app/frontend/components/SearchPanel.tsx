import type { ReactNode } from 'react'
import { Button, Group, Paper } from '@mantine/core'
import { Search } from 'lucide-react'

// 一覧画面の検索フォームの骨格。検索フィールド自体は画面固有なので children で受ける。
export default function SearchPanel({
  onSearch,
  children,
}: {
  onSearch: () => void
  children: ReactNode
}) {
  return (
    <Paper
      component="form"
      onSubmit={(e: React.FormEvent) => {
        e.preventDefault()
        onSearch()
      }}
      withBorder
      p="md"
      mb="lg"
      radius="md"
    >
      <Group align="flex-end">
        {children}
        <Button type="submit" variant="default" leftSection={<Search size={16} />}>
          検索
        </Button>
      </Group>
    </Paper>
  )
}
