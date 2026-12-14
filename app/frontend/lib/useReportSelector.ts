import { router } from '@inertiajs/react'
import { csvExportHref } from './csvExportHref'

// レポート画面共通の切り替え（算出期間・しきい値など）とCSV出力先。
// 切り替えはクエリパラメータでサーバーへ渡し、再集計はサーバーが行う
export function useReportSelector(path: string, paramName: string, value: number) {
  const onChangeSelector = (nextValue: string) => {
    router.get(path, { [paramName]: nextValue })
  }

  const onPageChange = (page: number) => {
    router.get(path, { [paramName]: value, page }, { preserveState: true })
  }

  const exportHref = csvExportHref(path, { [paramName]: String(value) })

  return { onChangeSelector, onPageChange, exportHref }
}
