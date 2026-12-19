import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import { useScreenPermissions } from '../../lib/useScreenPermissions'
import AiWeeklyReportsIndexView, { AiWeeklyReportDetail, AiWeeklyReportEntry } from './indexView'

// コンテナコンポーネント: レポートの選択と手動生成を担当し、
// 描画は View に委ねる。集計・文章化・生成可否はサーバー側が決める
export default function AiWeeklyReportsIndex({
  enabled,
  model,
  target_period_label,
  target_generated,
  reports,
  report,
}: {
  enabled: boolean
  model: string
  target_period_label: string
  target_generated: boolean
  reports: AiWeeklyReportEntry[]
  report: AiWeeklyReportDetail | null
}) {
  const permissions = useScreenPermissions('ai_weekly_reports')
  const [generating, setGenerating] = useState(false)

  const selectReport = (id: number) => {
    router.get('/ai_weekly_reports', { report_id: id })
  }

  const generateReport = () => {
    router.post(
      '/ai_weekly_reports',
      {},
      {
        onStart: () => setGenerating(true),
        onFinish: () => setGenerating(false),
      },
    )
  }

  return (
    <>
      <Head title="AI定期レポート" />
      <AiWeeklyReportsIndexView
        enabled={enabled}
        model={model}
        targetPeriodLabel={target_period_label}
        targetGenerated={target_generated}
        reports={reports}
        report={report}
        canGenerate={permissions.create}
        generating={generating}
        onSelectReport={selectReport}
        onGenerateReport={generateReport}
      />
    </>
  )
}
