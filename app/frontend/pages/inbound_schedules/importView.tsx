import { Link } from '@inertiajs/react'
import { Anchor, Button, FileInput, Group, Paper, Table, Text, Title } from '@mantine/core'
import { Upload } from 'lucide-react'

export type ImportResult = {
  imported: number
  skipped: number
  errors: { line: number; reason: string }[]
} | null

// プレゼンテーションコンポーネント: props とコールバックだけで描画し、送信処理は持たない
export default function InboundScheduleImportView({
  result,
  file,
  fileError,
  processing,
  onFileChange,
  onSubmit,
}: {
  result: ImportResult
  file: File | null
  fileError?: string | string[]
  processing: boolean
  onFileChange: (file: File | null) => void
  onSubmit: () => void
}) {
  return (
    <div>
      <Title order={2} mb="lg">
        入庫予定CSV取り込み
      </Title>

      <Text size="sm" c="dimmed" mb="sm">
        CSVの列: schedule_number, supplier_code, warehouse_code, scheduled_date, product_code,
        quantity（同じ入庫予定番号の行は1件に集約されます）
      </Text>
      <Text size="sm" mb="lg">
        <Anchor href="/inbound_schedules/template" underline="always">
          テンプレートCSVをダウンロード
        </Anchor>
      </Text>

      <Paper
        component="form"
        onSubmit={(e: React.FormEvent) => {
          e.preventDefault()
          onSubmit()
        }}
        withBorder
        radius="md"
        p="md"
        mb="lg"
        maw={600}
      >
        <Group align="flex-end">
          <FileInput
            label="CSVファイル"
            placeholder="ファイルを選択"
            accept=".csv,text/csv"
            value={file}
            onChange={onFileChange}
            error={Array.isArray(fileError) ? fileError.join('、') : fileError}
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

      <Button component={Link} href="/inbound_schedules" variant="subtle" color="gray">
        入庫予定一覧に戻る
      </Button>
    </div>
  )
}
