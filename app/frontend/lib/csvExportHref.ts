// CSVエクスポートのURL。現在の一覧と同じ（確定済みの）絞り込み条件をクエリに付ける
export function csvExportHref(basePath: string, filters: Record<string, string>) {
  return `${basePath}/export?${new URLSearchParams(filters).toString()}`
}
