import { Head, router, useForm } from '@inertiajs/react'
import UserConfirmationShowView from './showView'
import { errText } from '../../lib/format'

// コンテナコンポーネント: 状態と通信を担当し、描画は View に委ねる
export default function UserConfirmationsShow({
  token,
  email,
  valid,
  title,
  submit_label,
  password_label,
  code_ttl_seconds,
  notice,
  errors,
}: {
  token: string
  email: string | null
  valid: boolean
  title: string
  submit_label: string
  password_label: string
  code_ttl_seconds: number
  notice: string | null
  errors: Record<string, string | string[]>
}) {
  const { data, setData, post, processing } = useForm({
    token,
    confirmation_code: '',
    password: '',
    password_confirmation: '',
  })

  return (
    <>
      <Head title={title} />
      <UserConfirmationShowView
        email={email}
        valid={valid}
        title={title}
        submitLabel={submit_label}
        passwordLabel={password_label}
        codeTtlSeconds={code_ttl_seconds}
        notice={notice}
        error={errText(errors?.base)}
        code={data.confirmation_code}
        password={data.password}
        passwordConfirmation={data.password_confirmation}
        processing={processing}
        onCodeChange={(value) => setData('confirmation_code', value)}
        onPasswordChange={(value) => setData('password', value)}
        onPasswordConfirmationChange={(value) => setData('password_confirmation', value)}
        onSubmit={() => post('/confirmation')}
        onResendCode={() => router.post('/confirmation/resend_code', { token })}
      />
    </>
  )
}
