import { Button, Group, NativeSelect, NumberInput, Stack, Text } from '@mantine/core'
import { Plus, Trash2 } from 'lucide-react'
import { selectOptions } from '../lib/selectOptions'
import type { FormLine } from '../lib/useLineItems'
import type { LabeledOption } from '../types'

// 明細行エディタ（商品×個数）の共通コンポーネント（注文・入庫予定で共用）。
// 見出しと明細エラーの文言だけが画面ごとに異なるため props で受け取る。
export default function LineItemsEditor({
  title,
  lines,
  productVariants,
  productLabel = '商品',
  errorText,
  onLineChange,
  onAddLine,
  onRemoveLine,
}: {
  title: string
  lines: FormLine[]
  productVariants: LabeledOption[]
  productLabel?: string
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
              label={index === 0 ? productLabel : undefined}
              value={line.product_variant_id}
              onChange={(e) => onLineChange(index, 'product_variant_id', e.target.value)}
              data={selectOptions(productVariants, '選択してください')}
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
