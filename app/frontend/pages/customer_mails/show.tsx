import { Head } from '@inertiajs/react'
import CustomerMailsShowView, { CampaignDetail } from './showView'

// コンテナコンポーネント: 描画は View に委ねる
export default function CustomerMailsShow({ campaign }: { campaign: CampaignDetail }) {
  return (
    <>
      <Head title="メール通知詳細" />
      <CustomerMailsShowView campaign={campaign} />
    </>
  )
}
