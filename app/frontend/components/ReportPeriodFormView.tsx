import { Button, Group, TextInput } from '@mantine/core'
import type { ReactNode } from 'react'

// レポート画面共通の期間フォーム（から・まで・表示ボタン）。
// 粒度などの切り替えは画面ごとに違うため、children で受け取る
export default function ReportPeriodFormView({
  fromLabel,
  toLabel,
  formFrom,
  formTo,
  onFormFromChange,
  onFormToChange,
  onApplyPeriod,
  children,
}: {
  fromLabel: string
  toLabel: string
  formFrom: string
  formTo: string
  onFormFromChange: (value: string) => void
  onFormToChange: (value: string) => void
  onApplyPeriod: () => void
  children?: ReactNode
}) {
  return (
    <Group mb="md" align="flex-end">
      <TextInput
        label={fromLabel}
        type="date"
        value={formFrom}
        onChange={(e) => onFormFromChange(e.target.value)}
      />
      <TextInput
        label={toLabel}
        type="date"
        value={formTo}
        onChange={(e) => onFormToChange(e.target.value)}
      />
      <Button variant="default" onClick={onApplyPeriod}>
        表示
      </Button>
      {children}
    </Group>
  )
}
