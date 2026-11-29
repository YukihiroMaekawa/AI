import { Link, useForm } from '@inertiajs/react'
import { Button, Group, NativeSelect, Paper, Stack, TextInput } from '@mantine/core'

export type ShelfFormData = { location_id: number | string; code: string; name: string }
export type LocationOption = { id: number; label: string }

export default function ShelfForm({
  initial,
  locations,
  url,
  method,
  submitLabel,
  fixedFields,
}: {
  initial: ShelfFormData
  locations: LocationOption[]
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  fixedFields?: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<ShelfFormData>(initial)
  const submit = (e: React.FormEvent) => {
    e.preventDefault()
    if (method === 'post') post(url)
    else patch(url)
  }

  return (
    <Paper component="form" onSubmit={submit} withBorder radius="md" p="lg" maw={600}>
      <Stack>
        <NativeSelect
          label="ロケーション"
          value={data.location_id}
          disabled={fixedFields}
          onChange={(e) => setData('location_id', e.target.value)}
          data={[
            { value: '', label: '選択してください' },
            ...locations.map((loc) => ({ value: String(loc.id), label: loc.label })),
          ]}
          error={errors.location_id}
        />
        <TextInput
          label="棚コード"
          value={data.code}
          readOnly={fixedFields}
          onChange={(e) => setData('code', e.target.value)}
          error={errors.code}
        />
        <TextInput
          label="名称（任意）"
          value={data.name}
          onChange={(e) => setData('name', e.target.value)}
          error={errors.name}
        />
        <Group mt="xs">
          <Button type="submit" loading={processing}>
            {submitLabel}
          </Button>
          <Button component={Link} href="/shelves" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Stack>
    </Paper>
  )
}
