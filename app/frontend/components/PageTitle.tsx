import { Title } from '@mantine/core'
import type { MantineSpacing } from '@mantine/core'
import type { ReactNode } from 'react'

// ページ見出し。色はMantineテーマに任せ、ダークモードでも読めるようにする
export default function PageTitle({ children, mb }: { children: ReactNode; mb?: MantineSpacing }) {
  return (
    <Title order={2} mb={mb}>
      {children}
    </Title>
  )
}
