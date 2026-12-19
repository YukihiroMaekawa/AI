import { Button, Group, Stack, Text, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'

export type AreaComponentFormData = {
  id?: number
  prefecture: string
  municipality: string
  _destroy?: boolean
}

export type AreaFormData = {
  name: string
  area_components_attributes: AreaComponentFormData[]
}

export default function AreaFormView({
  data,
  errors,
  processing,
  submitLabel,
  onNameChange,
  onComponentChange,
  onAddComponent,
  onRemoveComponent,
  onSubmit,
}: {
  data: AreaFormData
  errors: Partial<Record<string, string | string[]>>
  processing: boolean
  submitLabel: string
  onNameChange: (value: string) => void
  onComponentChange: (index: number, field: 'prefecture' | 'municipality', value: string) => void
  onAddComponent: () => void
  onRemoveComponent: (index: number) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={720}>
      <Stack>
        <TextInput
          label="エリア名"
          value={data.name}
          onChange={(event) => onNameChange(event.target.value)}
          error={errText(errors.name)}
        />
        <Text size="sm" c="dimmed">
          都道府県だけを入力すると都道府県全域、市区町村も入力するとその市区町村に限定します。
        </Text>
        {data.area_components_attributes.map((component, index) =>
          component._destroy ? null : (
            <Group key={component.id ?? index} align="flex-start" wrap="nowrap">
              <TextInput
                label="都道府県"
                value={component.prefecture}
                onChange={(event) => onComponentChange(index, 'prefecture', event.target.value)}
                error={errText(errors['area_components.prefecture'])}
                style={{ flex: 1 }}
              />
              <TextInput
                label="市区町村（任意）"
                value={component.municipality}
                onChange={(event) => onComponentChange(index, 'municipality', event.target.value)}
                error={errText(errors['area_components.municipality'])}
                style={{ flex: 1 }}
              />
              <Button
                type="button"
                mt={25}
                variant="default"
                onClick={() => onRemoveComponent(index)}
              >
                削除
              </Button>
            </Group>
          ),
        )}
        {errText(errors.area_components) && (
          <Text c="red" size="sm">
            {errText(errors.area_components)}
          </Text>
        )}
        <Button type="button" variant="default" onClick={onAddComponent}>
          配送先を追加
        </Button>
        <FormActions submitLabel={submitLabel} processing={processing} backHref="/areas" />
      </Stack>
    </FormPaper>
  )
}
