import { Head, router, useForm } from '@inertiajs/react'
import {
  Button,
  Group,
  NativeSelect,
  NumberInput,
  Paper,
  Stack,
  Table,
  Text,
  Textarea,
} from '@mantine/core'
import { useState } from 'react'
import FormPaper from '../../components/FormPaper'
import PageTitle from '../../components/PageTitle'
import { errText } from '../../lib/format'
import { confirmAction } from '../../lib/confirm'
import { selectOptions } from '../../lib/selectOptions'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import type { LabeledOption } from '../../types'

type TicketVariantOption = { id: number; label: string }
type PerformanceOption = {
  id: number
  label: string
  ticket_variants: TicketVariantOption[]
  seat_types: string[]
}
type SalesUnitOption = {
  id: number
  label: string
  sale_method: string
  seat_type_selection_enabled: boolean
  performances: PerformanceOption[]
}
type ChoiceForm = {
  performance_id: string
  product_variant_id: string
  seat_type: string
  priority: number
}
type ApplicationForm = {
  sales_unit_id: string
  customer_id: string
  quantity: number
  choices: ChoiceForm[]
}
type Application = {
  id: number
  customer_label: string
  sales_unit_label: string
  quantity: number
  status_label: string
  payment_deadline_at: string
  winning_performance: string | null
  winning_seat_type: string | null
  order_number: string | null
  companion_names: string | null
  can_edit_companions: boolean
  can_confirm_payment: boolean
}
type DrawSalesUnit = { id: number; label: string }

export default function TicketApplicationsIndex({
  sales_units,
  draw_sales_units,
  customers,
  applications,
}: {
  sales_units: SalesUnitOption[]
  draw_sales_units: DrawSalesUnit[]
  customers: LabeledOption[]
  applications: Application[]
}) {
  const permissions = useScreenPermissions('ticket_applications')
  const form = useForm<ApplicationForm>({
    sales_unit_id: '',
    customer_id: '',
    quantity: 1,
    choices: [{ performance_id: '', product_variant_id: '', seat_type: '', priority: 1 }],
  })
  const errors = form.errors as unknown as Record<string, string | string[] | undefined>
  const [selectedSalesUnitId, setSelectedSalesUnitId] = useState('')
  const [companionNames, setCompanionNames] = useState<Record<number, string>>({})
  const selectedSalesUnit = sales_units.find((unit) => String(unit.id) === selectedSalesUnitId)

  const addChoice = () => {
    form.setData('choices', [
      ...form.data.choices,
      {
        performance_id: '',
        product_variant_id: '',
        seat_type: '',
        priority: form.data.choices.length + 1,
      },
    ])
  }
  const removeChoice = (index: number) => {
    form.setData(
      'choices',
      form.data.choices
        .filter((_, choiceIndex) => choiceIndex !== index)
        .map((choice, priority) => ({ ...choice, priority: priority + 1 })),
    )
  }

  return (
    <>
      <Head title="チケット申込・抽選" />
      <PageTitle mb="lg">チケット申込・抽選</PageTitle>
      {permissions.update && draw_sales_units.length > 0 && (
        <Paper withBorder radius="md" p="md" mb="lg">
          <Text fw={600} mb="sm">
            実行待ちの抽選
          </Text>
          <Group>
            {draw_sales_units.map((unit) => (
              <Button
                key={unit.id}
                variant="light"
                onClick={() =>
                  confirmAction(`「${unit.label}」の抽選を実行しますか？`, () =>
                    router.post('/ticket_applications/draw', { sales_unit_id: unit.id }),
                  )
                }
              >
                {unit.label}を抽選
              </Button>
            ))}
          </Group>
        </Paper>
      )}
      {permissions.create && (
        <FormPaper onSubmit={() => form.post('/ticket_applications')} maw={860} mb="lg">
          <Stack>
            <NativeSelect
              label="販売単位"
              value={form.data.sales_unit_id}
              onChange={(event) => {
                const id = event.target.value
                setSelectedSalesUnitId(id)
                form.setData('sales_unit_id', id)
                form.setData('choices', [
                  { performance_id: '', product_variant_id: '', seat_type: '', priority: 1 },
                ])
              }}
              data={[
                { value: '', label: '選択してください' },
                ...sales_units.map((unit) => ({
                  value: String(unit.id),
                  label: `${unit.label}（${unit.sale_method === 'lottery' ? '抽選' : '先着'}）`,
                })),
              ]}
              error={errText(errors.sales_unit_id)}
            />
            <NativeSelect
              label="顧客"
              value={form.data.customer_id}
              onChange={(event) => form.setData('customer_id', event.target.value)}
              data={selectOptions(customers, '選択してください')}
              error={errText(errors.customer_id)}
            />
            <NumberInput
              label="枚数（1申込4枚まで）"
              min={1}
              max={4}
              value={form.data.quantity}
              onChange={(value) => form.setData('quantity', Number(value) || 1)}
              error={errText(errors.quantity)}
            />
            {form.data.choices.map((choice, index) => {
              const performance = selectedSalesUnit?.performances.find(
                (item) => String(item.id) === choice.performance_id,
              )
              return (
                <Group key={index} align="end" wrap="nowrap">
                  <NativeSelect
                    label={`希望順位 ${index + 1}`}
                    value={choice.performance_id}
                    onChange={(event) => {
                      const choices = [...form.data.choices]
                      choices[index] = {
                        ...choice,
                        performance_id: event.target.value,
                        product_variant_id: '',
                        seat_type: '',
                      }
                      form.setData('choices', choices)
                    }}
                    data={[
                      { value: '', label: '公演を選択' },
                      ...(selectedSalesUnit?.performances || []).map((item) => ({
                        value: String(item.id),
                        label: item.label,
                      })),
                    ]}
                    error={errText(errors[`application_choices.${index}.performance_id`])}
                    style={{ flex: 1 }}
                  />
                  {selectedSalesUnit?.seat_type_selection_enabled && (
                    <NativeSelect
                      label="座席種別（任意）"
                      value={choice.seat_type}
                      onChange={(event) => {
                        const choices = [...form.data.choices]
                        choices[index] = { ...choice, seat_type: event.target.value }
                        form.setData('choices', choices)
                      }}
                      data={[
                        { value: '', label: '指定なし' },
                        ...(performance?.seat_types || []).map((seatType) => ({
                          value: seatType,
                          label: seatType,
                        })),
                      ]}
                      error={errText(errors[`application_choices.${index}.seat_type`])}
                      style={{ flex: 1 }}
                    />
                  )}
                  <NativeSelect
                    label="チケット種別"
                    value={choice.product_variant_id}
                    onChange={(event) => {
                      const choices = [...form.data.choices]
                      choices[index] = { ...choice, product_variant_id: event.target.value }
                      form.setData('choices', choices)
                    }}
                    data={selectOptions(performance?.ticket_variants || [], '種別を選択')}
                    error={errText(errors[`application_choices.${index}.product_variant_id`])}
                    style={{ flex: 1 }}
                  />
                  {form.data.choices.length > 1 && (
                    <Button variant="default" onClick={() => removeChoice(index)}>
                      削除
                    </Button>
                  )}
                </Group>
              )
            })}
            <Group justify="space-between">
              <Button variant="default" onClick={addChoice}>
                希望公演を追加
              </Button>
              <Button type="submit" loading={form.processing}>
                申込を登録
              </Button>
            </Group>
            {errors.base && <Text c="red">{errText(errors.base)}</Text>}
          </Stack>
        </FormPaper>
      )}
      <Text fw={600} mb="sm">
        申込一覧
      </Text>
      {applications.length === 0 ? (
        <Text c="dimmed">申込がありません</Text>
      ) : (
        <Paper withBorder radius="md" style={{ overflow: 'hidden' }}>
          <Table.ScrollContainer minWidth={900}>
            <Table striped highlightOnHover>
              <Table.Thead>
                <Table.Tr>
                  <Table.Th>顧客</Table.Th>
                  <Table.Th>販売単位</Table.Th>
                  <Table.Th>枚数</Table.Th>
                  <Table.Th>状態</Table.Th>
                  <Table.Th>当選公演</Table.Th>
                  <Table.Th>希望座席種別</Table.Th>
                  <Table.Th>入金期限</Table.Th>
                  <Table.Th>注文番号</Table.Th>
                  <Table.Th>同行者</Table.Th>
                  <Table.Th>操作</Table.Th>
                </Table.Tr>
              </Table.Thead>
              <Table.Tbody>
                {applications.map((application) => (
                  <Table.Tr key={application.id}>
                    <Table.Td>{application.customer_label}</Table.Td>
                    <Table.Td>{application.sales_unit_label}</Table.Td>
                    <Table.Td>{application.quantity}</Table.Td>
                    <Table.Td>{application.status_label}</Table.Td>
                    <Table.Td>{application.winning_performance || '—'}</Table.Td>
                    <Table.Td>{application.winning_seat_type || '指定なし'}</Table.Td>
                    <Table.Td>{application.payment_deadline_at}</Table.Td>
                    <Table.Td>{application.order_number || '—'}</Table.Td>
                    <Table.Td>
                      {permissions.update && application.can_edit_companions ? (
                        <Group align="end" wrap="nowrap">
                          <Textarea
                            aria-label="同行者名（1行に1名）"
                            value={
                              companionNames[application.id] ?? application.companion_names ?? ''
                            }
                            onChange={(event) =>
                              setCompanionNames({
                                ...companionNames,
                                [application.id]: event.target.value,
                              })
                            }
                            autosize
                            minRows={1}
                          />
                          <Button
                            size="xs"
                            variant="subtle"
                            onClick={() =>
                              router.patch(`/ticket_applications/${application.id}/companions`, {
                                ticket_application: {
                                  companion_names:
                                    companionNames[application.id] ??
                                    application.companion_names ??
                                    '',
                                },
                              })
                            }
                          >
                            保存
                          </Button>
                        </Group>
                      ) : (
                        application.companion_names || '—'
                      )}
                    </Table.Td>
                    <Table.Td>
                      {permissions.update && application.can_confirm_payment && (
                        <Button
                          size="xs"
                          variant="subtle"
                          onClick={() =>
                            router.post(`/ticket_applications/${application.id}/confirm_payment`, {
                              payment_method: 'bank_transfer',
                            })
                          }
                        >
                          入金確認
                        </Button>
                      )}
                    </Table.Td>
                  </Table.Tr>
                ))}
              </Table.Tbody>
            </Table>
          </Table.ScrollContainer>
        </Paper>
      )}
    </>
  )
}
