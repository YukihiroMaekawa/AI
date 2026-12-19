import { Button, Card, Group, SegmentedControl, Text } from '@mantine/core'
import { Download } from 'lucide-react'
import type { ReactNode } from 'react'
import PageTitle from './PageTitle'
import Pager from './Pager'
import type { Pagination } from '../types'

type SelectorOption = { value: number; label: string }

// レポート画面共通の枠: 見出し・CSVダウンロード・説明・期間などの
// 切り替え・結果カード。表の中身と説明文は各レポートが渡し、
// 判定や集計はサーバー側が済ませた値を表示するだけにする
export default function ReportPageView({
  title,
  description,
  exportHref,
  selectorLabel,
  selectorValue,
  selectorOptions,
  selectorOptionSuffix,
  onChangeSelector,
  emptyMessage,
  isEmpty,
  pagination,
  onPageChange,
  filterControl,
  children,
}: {
  title: string
  description: ReactNode
  exportHref: string
  selectorLabel: string
  selectorValue: number
  selectorOptions: (number | SelectorOption)[]
  selectorOptionSuffix?: string
  onChangeSelector: (value: string) => void
  emptyMessage: string
  isEmpty: boolean
  pagination: Pagination
  onPageChange: (page: number) => void
  filterControl?: ReactNode
  children: ReactNode
}) {
  return (
    <div>
      <Group justify="space-between" mb="xs">
        <PageTitle>{title}</PageTitle>
        <Button
          component="a"
          href={exportHref}
          variant="default"
          leftSection={<Download size={16} />}
        >
          CSVダウンロード
        </Button>
      </Group>
      <Text c="dimmed" size="sm" mb="lg">
        {description}
      </Text>

      <Group mb="md">
        <Text size="sm">{selectorLabel}</Text>
        <SegmentedControl
          value={String(selectorValue)}
          onChange={onChangeSelector}
          data={selectorOptions.map((option) =>
            typeof option === 'number'
              ? { value: String(option), label: `${option}${selectorOptionSuffix}` }
              : { value: String(option.value), label: option.label },
          )}
        />
      </Group>

      {filterControl}

      <Card withBorder radius="lg" padding="lg">
        {isEmpty ? (
          <Text c="dimmed" size="sm">
            {emptyMessage}
          </Text>
        ) : (
          children
        )}
      </Card>
      <Pager pagination={pagination} onPageChange={onPageChange} />
    </div>
  )
}
