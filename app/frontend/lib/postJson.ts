// CSRFトークン付きJSON POSTの共通入口。
// 照合NG等もHTTP 200で返るAPIでは、!res.ok はセッション切れや
// サーバーエラー等の本当の通信失敗だけを指すため、例外にして
// 呼び出し側でメッセージ表示する（無言で失敗しない）
export async function postJson<T>(url: string, body: Record<string, unknown>): Promise<T> {
  const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
  const res = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'X-CSRF-Token': token || '' },
    body: JSON.stringify(body),
  })
  if (!res.ok) throw new Error(`HTTP ${res.status}`)
  return res.json() as Promise<T>
}
