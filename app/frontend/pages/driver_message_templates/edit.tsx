import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import MessageTemplateForm from '../message_templates/form'
import type { MessageTemplateFormData } from '../message_templates/formView'

export default function DriverMessageTemplateEdit({
  message_template,
}: {
  message_template: MessageTemplateFormData & { id: number }
}) {
  return (
    <>
      <Head title="ドライバー向け定型文編集" />
      <PageTitle mb="lg">ドライバー向け定型文編集</PageTitle>
      <MessageTemplateForm
        initial={message_template}
        url={`/driver_message_templates/${message_template.id}`}
        method="patch"
        submitLabel="更新する"
        backHref="/driver_message_templates"
      />
    </>
  )
}
