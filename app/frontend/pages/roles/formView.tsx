import { Alert, Checkbox, Group, Stack, Table, Text, TextInput } from '@mantine/core'
import FormActions from '../../components/FormActions'
import FormPaper from '../../components/FormPaper'
import { errText } from '../../lib/format'

export type ScreenGroup = {
  group: string
  screens: { key: string; label: string }[]
}

export type Operation = {
  key: string
  label: string
}

export type RoleFormData = {
  name: string
  permissions: Record<string, string[]>
}

// プレゼンテーションコンポーネント: 値とコールバックだけで描画する。
// 画面ごとに参照・追加・編集・削除を設定し、参照が無い画面では
// 後続の操作を付けられない（サーバー側でも強制する）。
// 管理者ロールは全画面・全操作チェック済み・編集不可で表示する
export default function RoleFormView({
  data,
  errors,
  processing,
  submitLabel,
  screenGroups,
  operations,
  editable,
  onNameChange,
  onOperationToggle,
  onSubmit,
}: {
  data: RoleFormData
  errors: Partial<Record<keyof RoleFormData, string | string[]>>
  processing: boolean
  submitLabel: string
  screenGroups: ScreenGroup[]
  operations: Operation[]
  editable: boolean
  onNameChange: (name: string) => void
  onOperationToggle: (screenKey: string, operationKey: string, checked: boolean) => void
  onSubmit: () => void
}) {
  return (
    <FormPaper onSubmit={onSubmit} maw={760}>
      <Stack>
        {!editable && (
          <Alert color="blue" variant="light">
            管理者ロールは全画面・全操作が可能で、編集できません。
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
          画面ごとの操作権限
        </Text>
        <Text size="xs" c="dimmed">
          参照が前提です。参照を付けていない画面には追加・編集・削除を付けられません。
        </Text>
        {screenGroups.map((group) => (
          <div key={group.group}>
            <Text size="xs" c="dimmed" fw={600} mb={6}>
              {group.group}
            </Text>
            <Table withTableBorder>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th>画面</Table.Th>
                  {operations.map((operation) => (
                    <Table.Th key={operation.key} ta="center">
                      {operation.label}
                    </Table.Th>
                  ))}
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {group.screens.map((screen) => {
                  const granted = data.permissions[screen.key] ?? []
                  const readable = granted.includes('read')
                  return (
                    <Table.Tr key={screen.key}>
                      <Table.Td>{screen.label}</Table.Td>
                      {operations.map((operation) => (
                        <Table.Td key={operation.key}>
                          <Group justify="center">
                            <Checkbox
                              aria-label={`${screen.label}の${operation.label}権限`}
                              checked={granted.includes(operation.key)}
                              disabled={!editable || (operation.key !== 'read' && !readable)}
                              onChange={(e) =>
                                onOperationToggle(
                                  screen.key,
                                  operation.key,
                                  e.currentTarget.checked,
                                )
                              }
                            />
                          </Group>
                        </Table.Td>
                      ))}
                    </Table.Tr>
                  )
                })}
              </Table.Tbody>
            </Table>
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
