import type { FormDataKeys, FormDataType } from '@inertiajs/core'
import { useForm } from '@inertiajs/react'

// マスターフォーム共通の useForm ラッパー。
// 送信（post/patch の分岐）とフィールド変更（setData への値の受け渡し）を共通化する。
export function useMasterForm<T extends FormDataType<T>>(
  initial: T,
  url: string,
  method: 'post' | 'patch',
) {
  const { data, setData, post, patch, processing, errors } = useForm<T>(initial)

  const submit = () => {
    if (method === 'post') post(url)
    else patch(url)
  }

  const onFieldChange = (field: keyof T, value: string | number | boolean | File | null) => {
    setData(field as FormDataKeys<T>, value as T[keyof T])
  }

  return { data, errors, processing, submit, onFieldChange }
}
