import { Link } from '@inertiajs/react'
import { Anchor, Button, FileInput, Group, Paper, Text, Title } from '@mantine/core'
import { Upload } from 'lucide-react'

// CSV取り込み画面の共通 View（注文・入庫予定で共用）。
// 対象ごとの差分（タイトル・列説明・テンプレートURL・戻り先）は props で受け取る。
// プレゼンテーションコンポーネント: props とコールバックだけで描画し、送信処理は持たない
export default function CsvImportView({
  title,
  columnsText,
  templateUrl,
  backUrl,
  backLabel,
  file,
  fileError,
  processing,
  onFileChange,
  onSubmit,
}: {
  title: string
  columnsText: string
  templateUrl: string
  backUrl: string
  backLabel: string
  file: File | null
  fileError?: string | string[]
  processing: boolean
  onFileChange: (file: File | null) => void
  onSubmit: () => void
}) {
  return (
    <div>
      <Title order={2} mb="lg">
        {title}
      </Title>

      <Text size="sm" c="dimmed" mb="sm">
        {columnsText}
      </Text>
      <Text size="sm" mb="lg">
        <Anchor href={templateUrl} underline="always">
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

      <Button component={Link} href={backUrl} variant="subtle" color="gray">
        {backLabel}
      </Button>
    </div>
  )
}
