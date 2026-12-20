import { Card, List, Stack, Table, Text, Title } from '@mantine/core'
import { formatNumber } from '../../../lib/format'
import type { InquiryThemeAnalysis } from './types'

export default function ThemeAnalysisView({ analysis }: { analysis: InquiryThemeAnalysis }) {
  return (
    <Card withBorder radius="lg" padding="lg">
      <Title order={3} mb="md">
        顧客の声のAI分析
      </Title>
      {!analysis.enabled && (
        <Text c="dimmed" size="sm">
          GEMINI_API_KEY が未設定のため、AI分析は無効です。
        </Text>
      )}
      {analysis.enabled && analysis.failed && (
        <Text c="dimmed" size="sm">
          AI分析に失敗しました。時間をおいて再度お試しください。
        </Text>
      )}
      {analysis.enabled && !analysis.failed && analysis.analyzed_count === 0 && (
        <Text c="dimmed" size="sm">
          分析できる問い合わせ本文がありません。
        </Text>
      )}
      {analysis.enabled && !analysis.failed && analysis.analyzed_count > 0 && (
        <Stack gap="md">
          <Text c="dimmed" size="sm">
            個人情報を除いた問い合わせ本文 {formatNumber(analysis.analyzed_count)}件を分析しました。
          </Text>
          <div>
            <Title order={4} mb="xs">
              不満・要望のテーマ
            </Title>
            {analysis.themes.length === 0 ? (
              <Text c="dimmed" size="sm">
                共通するテーマは見つかりませんでした。
              </Text>
            ) : (
              <Table>
                <Table.Thead>
                  <Table.Tr>
                    <Table.Th>テーマ</Table.Th>
                    <Table.Th>件数</Table.Th>
                  </Table.Tr>
                </Table.Thead>
                <Table.Tbody>
                  {analysis.themes.map((theme) => (
                    <Table.Tr key={theme.name}>
                      <Table.Td>{theme.name}</Table.Td>
                      <Table.Td>{formatNumber(theme.count)}件</Table.Td>
                    </Table.Tr>
                  ))}
                </Table.Tbody>
              </Table>
            )}
          </div>
          {analysis.trend_rows.length > 0 && analysis.themes.length > 0 && (
            <div>
              <Title order={4} mb="xs">
                テーマ別の推移
              </Title>
              <Table.ScrollContainer minWidth={500}>
                <Table>
                  <Table.Thead>
                    <Table.Tr>
                      <Table.Th>期間</Table.Th>
                      {analysis.themes.map((theme) => (
                        <Table.Th key={theme.name}>{theme.name}</Table.Th>
                      ))}
                    </Table.Tr>
                  </Table.Thead>
                  <Table.Tbody>
                    {analysis.trend_rows.map((row) => (
                      <Table.Tr key={row.key}>
                        <Table.Td>{row.label}</Table.Td>
                        {analysis.themes.map((theme) => (
                          <Table.Td key={theme.name}>
                            {formatNumber(row.theme_counts[theme.name] ?? 0)}件
                          </Table.Td>
                        ))}
                      </Table.Tr>
                    ))}
                  </Table.Tbody>
                </Table>
              </Table.ScrollContainer>
            </div>
          )}
          {analysis.suggestions.length > 0 && (
            <div>
              <Title order={4} mb="xs">
                改善提案
              </Title>
              <List>
                {analysis.suggestions.map((suggestion, index) => (
                  <List.Item key={`${index}-${suggestion}`}>{suggestion}</List.Item>
                ))}
              </List>
            </div>
          )}
        </Stack>
      )}
    </Card>
  )
}
