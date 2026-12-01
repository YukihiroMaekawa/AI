import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import ReceivingView, { ReceivingLine, ReceivingScheduleInfo } from './receivingView'
import { confirmAction } from '../../lib/confirm'
import type { LabeledOption } from '../../types'

// コンテナコンポーネント: 状態と通信（棚の選択・入庫確定・入庫取消）を担当し、描画は View に委ねる
export default function InboundReceiving({
  schedule,
  mode,
  lines,
  shelf_options,
}: {
  schedule: ReceivingScheduleInfo
  mode: 'pending' | 'received'
  lines: ReceivingLine[]
  shelf_options?: LabeledOption[]
}) {
  const [selections, setSelections] = useState<Record<number, string>>(() =>
    Object.fromEntries(lines.map((line) => [line.id, ''])),
  )
  const allSelected = lines.every((line) => selections[line.id])

  const receive = () => {
    confirmAction('この内容で入庫を確定しますか？', () =>
      router.post(`/inbound_schedules/${schedule.id}/receiving`, {
        lines: lines.map((line) => ({ id: line.id, shelf_id: selections[line.id] })),
      }),
    )
  }

  const cancel = () => {
    confirmAction('入庫を取り消しますか？入庫分は棚の在庫から差し引かれます。', () =>
      router.delete(`/inbound_schedules/${schedule.id}/receiving`),
    )
  }

  return (
    <>
      <Head title={mode === 'pending' ? '入庫確定' : '入庫取消'} />
      <ReceivingView
        schedule={schedule}
        mode={mode}
        lines={lines}
        shelfOptions={shelf_options ?? []}
        selections={selections}
        allSelected={allSelected}
        onSelect={(lineId, shelfId) => setSelections({ ...selections, [lineId]: shelfId })}
        onReceive={receive}
        onCancel={cancel}
      />
    </>
  )
}
