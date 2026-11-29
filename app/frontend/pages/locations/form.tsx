import { Link, useForm } from '@inertiajs/react'
import { Button, Group, Paper, Stack, TextInput } from '@mantine/core'

export type LocationFormData = { code: string; name: string }

export default function LocationForm({
  initial,
  url,
  method,
  submitLabel,
  codeReadOnly,
}: {
  initial: LocationFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
}) {
  const { data, setData, post, patch, processing, errors } = useForm<LocationFormData>(initial)
  const submit = (e: React.FormEvent) => {
    e.preventDefault()
    if (method === 'post') post(url)
    else patch(url)
  }

  return (
    <Paper component="form" onSubmit={submit} withBorder radius="md" p="lg" maw={600}>
      <Stack>
        <TextInput
          label="ロケーションコード"
          value={data.code}
          readOnly={codeReadOnly}
          onChange={(e) => setData('code', e.target.value)}
          error={errors.code}
        />
        <TextInput
          label="名称"
          value={data.name}
          onChange={(e) => setData('name', e.target.value)}
          error={errors.name}
        />
        <Group mt="xs">
          <Button type="submit" loading={processing}>
            {submitLabel}
          </Button>
          <Button component={Link} href="/locations" variant="subtle" color="gray">
            一覧に戻る
          </Button>
        </Group>
      </Stack>
    </Paper>
  )
}
