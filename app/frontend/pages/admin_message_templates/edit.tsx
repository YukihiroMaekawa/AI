import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import MessageTemplateForm from '../message_templates/form'
import type { MessageTemplateFormData } from '../message_templates/formView'

export default function AdminMessageTemplateEdit({
  message_template,
}: {
  message_template: MessageTemplateFormData & { id: number }
}) {
  return (
    <>
      <Head title="管理者向け定型文編集" />
      <PageTitle mb="lg">管理者向け定型文編集</PageTitle>
      <MessageTemplateForm
        initial={message_template}
        url={`/admin_message_templates/${message_template.id}`}
        method="patch"
        submitLabel="更新する"
        backHref="/admin_message_templates"
      />
    </>
  )
}
