import { Head, Link, useForm } from '@inertiajs/react'
import { Anchor, Button, FileInput, Group, Paper, Table, Text, Title } from '@mantine/core'
import { Upload } from 'lucide-react'

type ImportResult = {
  imported: number
  skipped: number
  errors: { line: number; reason: string }[]
} | null

export default function OrderImport({ result }: { result: ImportResult }) {
  const { data, setData, post, processing, errors } = useForm<{ file: File | null }>({ file: null })

  const submit = (e: React.FormEvent) => {
    e.preventDefault()
    post('/orders/import')
  }

  return (
    <div>
      <Head title="注文CSV取り込み" />
      <Title order={2} mb="lg">
        注文CSV取り込み
      </Title>

      <Text size="sm" c="dimmed" mb="sm">
        CSVの列: order_number, product_code, quantity, recipient_name, recipient_address,
        recipient_phone, delivery_date, status（statusが空の場合は未出荷になります）
      </Text>
      <Text size="sm" mb="lg">
        <Anchor href="/orders/template" underline="always">
          テンプレートCSVをダウンロード
        </Anchor>
      </Text>

      <Paper component="form" onSubmit={submit} withBorder radius="md" p="md" mb="lg" maw={600}>
        <Group align="flex-end">
          <FileInput
            label="CSVファイル"
            placeholder="ファイルを選択"
            accept=".csv,text/csv"
            value={data.file}
            onChange={(file) => setData('file', file)}
            error={errors.file}
            style={{ flex: 1 }}
          />
          <Button type="submit" loading={processing} leftSection={<Upload size={16} />}>
            取り込む
          </Button>
        </Group>
      </Paper>

      {result && (
        <Paper withBorder radius="md" p="md" mb="lg">
          <Title order={4} mb="sm">
            取り込み結果
          </Title>
          <Text size="sm" mb="sm">
            取り込み {result.imported} 件 / スキップ {result.skipped} 件
          </Text>
          {result.errors.length > 0 && (
            <Table>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th>行</Table.Th>
                  <Table.Th>理由</Table.Th>
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {result.errors.map((error, i) => (
                  <Table.Tr key={i}>
                    <Table.Td>{error.line}</Table.Td>
                    <Table.Td>{error.reason}</Table.Td>
                  </Table.Tr>
                ))}
              </Table.Tbody>
            </Table>
          )}
        </Paper>
      )}

      <Button component={Link} href="/orders" variant="subtle" color="gray">
        注文一覧に戻る
      </Button>
    </div>
  )
}
