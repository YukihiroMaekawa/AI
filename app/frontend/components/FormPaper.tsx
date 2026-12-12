import type { ReactNode } from 'react'
import { Paper } from '@mantine/core'

// フォーム画面の外枠（Paper + 送信時の preventDefault）の定型。
// 幅・余白だけが画面ごとに違うため props で受ける。既定はマスターフォームの形
export default function FormPaper({
  onSubmit,
  maw,
  p = 'lg',
  mb,
  children,
}: {
  onSubmit: () => void
  maw?: number
  p?: string
  mb?: string
  children: ReactNode
}) {
  return (
    <Paper
      component="form"
      onSubmit={(e: React.FormEvent) => {
        e.preventDefault()
        onSubmit()
      }}
      withBorder
      radius="md"
      p={p}
      mb={mb}
      maw={maw}
    >
      {children}
    </Paper>
  )
}
