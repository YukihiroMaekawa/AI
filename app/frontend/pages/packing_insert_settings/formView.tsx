import {
  Button,
  Group,
  NativeSelect,
  NumberInput,
  Paper,
  Stack,
  Text,
  TextInput,
} from '@mantine/core'
import { Plus, Trash2 } from 'lucide-react'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'
import { selectOptions } from '../../lib/selectOptions'
import type {
  PackingInsertSettingFormData,
  PackingInsertSettingFormOptions,
  PackingInsertSettingItemForm,
} from './form/types'

export default function PackingInsertSettingFormView({
  data,
  errors,
  options,
  processing,
  submitLabel,
  onFieldChange,
  onTargetTypeChange,
  onItemChange,
  onAddItem,
  onRemoveItem,
  onSubmit,
}: {
  data: PackingInsertSettingFormData
  errors: Record<string, string | string[] | undefined>
  options: PackingInsertSettingFormOptions
  processing: boolean
  submitLabel: string
  onFieldChange: (
    field: 'product_id' | 'product_plan_id' | 'customer_id' | 'starts_on' | 'ends_on',
    value: string,
  ) => void
  onTargetTypeChange: (value: string) => void
  onItemChange: (index: number, patch: Partial<PackingInsertSettingItemForm>) => void
  onAddItem: () => void
  onRemoveItem: (index: number) => void
  onSubmit: () => void
}) {
  const targetOptions =
    {
      product: options.products,
      product_plan: options.product_plans,
      customer: options.customers,
    }[data.target_type] ?? []
  const targetField = data.target_type === 'product' ? 'product_id' : 'product_plan_id'
  const selectedTargetField = data.target_type === 'customer' ? 'customer_id' : targetField

  return (
    <FormPaper onSubmit={onSubmit} maw={760}>
      <Stack>
        <NativeSelect
          label="対象の種類"
          value={data.target_type}
          data={options.target_types.map(({ value, label }) => ({ value, label }))}
          onChange={(event) => onTargetTypeChange(event.currentTarget.value)}
          error={errText(errors.target_type)}
        />
        {data.target_type !== 'all_orders' && (
          <NativeSelect
            label="対象"
            value={String(data[selectedTargetField])}
            data={selectOptions(targetOptions, '選択してください')}
            onChange={(event) => onFieldChange(selectedTargetField, event.currentTarget.value)}
            error={errText(errors.product_id ?? errors.product_plan_id ?? errors.customer_id)}
          />
        )}
        <Group grow align="flex-start">
          <TextInput
            type="date"
            label="開始日"
            description="注文登録日で期間を判定します"
            value={data.starts_on}
            onChange={(event) => onFieldChange('starts_on', event.currentTarget.value)}
            error={errText(errors.starts_on)}
          />
          <TextInput
            type="date"
            label="終了日"
            value={data.ends_on}
            onChange={(event) => onFieldChange('ends_on', event.currentTarget.value)}
            error={errText(errors.ends_on)}
          />
        </Group>
        <Text fw={600}>同梱する戸籍と数量</Text>
        {errText(errors.items) && (
          <Text size="xs" c="red">
            {errText(errors.items)}
          </Text>
        )}
        {data.items_attributes.map((item, index) => {
          if (item._destroy) return null
          return (
            <Paper key={item.id ?? `new-${index}`} withBorder p="sm">
              <Group align="flex-start">
                <NativeSelect
                  style={{ flex: 1 }}
                  label="同梱物"
                  value={String(item.product_registry_id)}
                  data={selectOptions(options.insert_items, '選択してください')}
                  onChange={(event) =>
                    onItemChange(index, { product_registry_id: event.currentTarget.value })
                  }
                  error={errText(errors[`items.product_registry_id.${index}`])}
                />
                <NumberInput
                  label="数量"
                  min={1}
                  step={1}
                  value={item.quantity === '' ? '' : Number(item.quantity)}
                  onChange={(value) =>
                    onItemChange(index, { quantity: value === '' ? '' : Number(value) })
                  }
                  error={errText(errors[`items.quantity.${index}`])}
                  w={110}
                />
                <Button
                  aria-label="同梱物を削除"
                  color="red"
                  variant="subtle"
                  mt={24}
                  onClick={() => onRemoveItem(index)}
                >
                  <Trash2 size={16} />
                </Button>
              </Group>
            </Paper>
          )
        })}
        <Button
          variant="light"
          leftSection={<Plus size={14} />}
          onClick={onAddItem}
          disabled={options.insert_items.length === 0}
        >
          同梱物を追加
        </Button>
        {errText(errors.base) && (
          <Text size="xs" c="red">
            {errText(errors.base)}
          </Text>
        )}
        <FormActions
          submitLabel={submitLabel}
          processing={processing}
          backHref="/packing_insert_settings"
        />
      </Stack>
    </FormPaper>
  )
}
