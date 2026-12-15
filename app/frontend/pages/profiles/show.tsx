import { Head, router } from '@inertiajs/react'
import { useState } from 'react'
import PageTitle from '../../components/PageTitle'
import ProfileShowView from './showView'
import { errText } from '../../lib/format'
import { usePageErrors } from '../../lib/usePageErrors'

// コンテナコンポーネント: 状態と通信を担当し、描画は View に委ねる。
// 同じ画面へ redirect する操作のため useForm は使わず router で送る
// （useForm だと遷移イベントが発火せず、flash とヘッダーの名前が
// 更新されない。エラーは共有 props の errors から取る）
export default function ProfilesShow({
  profile,
}: {
  profile: { name: string; email: string; role_name: string }
}) {
  const errors = usePageErrors()
  const [name, setName] = useState(profile.name)
  const [currentPassword, setCurrentPassword] = useState('')
  const [nameProcessing, setNameProcessing] = useState(false)
  const [passwordProcessing, setPasswordProcessing] = useState(false)

  return (
    <div>
      <Head title="プロフィール" />
      <PageTitle mb="lg">プロフィール</PageTitle>
      <ProfileShowView
        email={profile.email}
        roleName={profile.role_name}
        name={name}
        nameError={errText(errors.name)}
        nameProcessing={nameProcessing}
        onNameChange={setName}
        onNameSubmit={() =>
          router.patch(
            '/profile',
            { name },
            {
              onStart: () => setNameProcessing(true),
              onFinish: () => setNameProcessing(false),
            },
          )
        }
        currentPassword={currentPassword}
        currentPasswordError={errText(errors.current_password)}
        passwordProcessing={passwordProcessing}
        onCurrentPasswordChange={setCurrentPassword}
        onPasswordSubmit={() =>
          router.post(
            '/profile/password_reset',
            { current_password: currentPassword },
            {
              onStart: () => setPasswordProcessing(true),
              onFinish: () => {
                setPasswordProcessing(false)
                setCurrentPassword('')
              },
            },
          )
        }
      />
    </div>
  )
}
