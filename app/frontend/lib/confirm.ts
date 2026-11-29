// 確認ダイアログ付きでアクションを実行する共通ヘルパー。
// 削除・取消・確定など、取り返しのつかない操作の前に使う。
export function confirmAction(message: string, action: () => void): void {
  if (window.confirm(message)) {
    action()
  }
}
