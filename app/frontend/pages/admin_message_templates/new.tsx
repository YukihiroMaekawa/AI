import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import MessageTemplateForm from '../message_templates/form'
import type { MessageTemplateFormData } from '../message_templates/formView'

export default function AdminMessageTemplateNew({
  message_template,
}: {
  message_template: MessageTemplateFormData
}) {
  return (
    <>
      <Head title="管理者向け定型文登録" />
      <PageTitle mb="lg">管理者向け定型文登録</PageTitle>
      <MessageTemplateForm
        initial={message_template}
        url="/admin_message_templates"
        method="post"
        submitLabel="登録する"
        backHref="/admin_message_templates"
      />
    </>
  )
}
