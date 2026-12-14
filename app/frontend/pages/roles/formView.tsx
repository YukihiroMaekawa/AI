import { Alert, Checkbox, SimpleGrid, Stack, Text, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'

export type ScreenGroup = {
  group: string
  screens: { key: string; label: string }[]
}

export type RoleFormData = {
  name: string
  screen_keys: string[]
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画する。
// 管理者ロールは全画面チェック済み・編集不可で表示する（判定はサーバー側）
export default function RoleFormView({
  data,
  errors,
  processing,
  submitLabel,
  screenGroups,
  editable,
  onNameChange,
  onScreenToggle,
  onSubmit,
}: {
  data: RoleFormData
  errors: Partial<Record<keyof RoleFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  screenGroups: ScreenGroup[]
  editable: boolean
  onNameChange: (name: string) => void
  onScreenToggle: (key: string, checked: boolean) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={760}>
      <Stack>
        {!editable && (
          <Alert color="blue" variant="light">
            管理者ロールは全画面にアクセスでき、編集できません。
          </Alert>
        )}
        <TextInput
          label="ロール名"
          value={data.name}
          readOnly={!editable}
          onChange={(e) => onNameChange(e.target.value)}
          error={errText(errors.name)}
        />
        <Text size="sm" fw={600}>
          アクセスできる画面
        </Text>
        {screenGroups.map((group) => (
          <div key={group.group}>
            <Text size="xs" c="dimmed" fw={600} mb={6}>
              {group.group}
            </Text>
            <SimpleGrid cols={{ base: 2, sm: 3 }} spacing="xs">
              {group.screens.map((screen) => (
                <Checkbox
                  key={screen.key}
                  label={screen.label}
                  checked={data.screen_keys.includes(screen.key)}
                  disabled={!editable}
                  onChange={(e) => onScreenToggle(screen.key, e.currentTarget.checked)}
                />
              ))}
            </SimpleGrid>
          </div>
        ))}
        {editable ? (
          <FormActions submitLabel={submitLabel} processing={processing} backHref="/roles" />
        ) : (
          <FormActions submitLabel="一覧に戻る" processing={false} backHref="/roles" />
        )}
      </Stack>
    </FormPaper>
  )
}
