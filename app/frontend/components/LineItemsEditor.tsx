import { Button, Group, NativeSelect, NumberInput, Stack, Text } from '@mantine/core'
import { Plus, Trash2 } from 'lucide-react'
import type { FormLine } from '../lib/useLineItems'
import type { LabeledOption } from '../types'

// 明細行エディタ（商品×個数）の共通コンポーネント（注文・入庫予定で共用）。
// 見出しと明細エラーの文言だけが画面ごとに異なるため props で受け取る。
export default function LineItemsEditor({
  title,
  lines,
  products,
  errorText,
  onLineChange,
  onAddLine,
  onRemoveLine,
}: {
  title: string
  lines: FormLine[]
  products: LabeledOption[]
  errorText?: string
  onLineChange: (index: number, field: keyof FormLine, value: string | number) => void
  onAddLine: () => void
  onRemoveLine: (index: number) => void
}) {
  return (
    <div>
      <Text size="sm" fw={500} mb="xs">
        {title}
      </Text>
      <Stack gap="xs">
        {lines.map((line, index) => (
          <Group key={index} align="flex-end" wrap="nowrap">
            <NativeSelect
              label={index === 0 ? '商品' : undefined}
              value={line.product_id}
              onChange={(e) => onLineChange(index, 'product_id', e.target.value)}
              data={[
                { value: '', label: '選択してください' },
                ...products.map((p) => ({ value: String(p.id), label: p.label })),
              ]}
              style={{ flex: 1 }}
            />
            <NumberInput
              label={index === 0 ? '個数' : undefined}
              min={1}
              step={1}
              value={line.quantity}
              onChange={(value) => onLineChange(index, 'quantity', Number(value))}
              w={110}
            />
            <Button
              variant="subtle"
              color="red"
              px="xs"
              disabled={lines.length <= 1}
              onClick={() => onRemoveLine(index)}
              aria-label="明細を削除"
            >
              <Trash2 size={16} />
            </Button>
          </Group>
        ))}
      </Stack>
      <Button
        variant="light"
        size="xs"
        mt="xs"
        leftSection={<Plus size={14} />}
        onClick={onAddLine}
      >
        明細を追加
      </Button>
      {errorText && (
        <Text size="sm" c="red" mt="xs">
          {errorText}
        </Text>
      )}
    </div>
  )
}
