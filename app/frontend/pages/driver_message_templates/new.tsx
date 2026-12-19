import { Head } from '@inertiajs/react'
import PageTitle from '../../components/PageTitle'
import MessageTemplateForm from '../message_templates/form'
import type { MessageTemplateFormData } from '../message_templates/formView'

export default function DriverMessageTemplateNew({
  message_template,
}: {
  message_template: MessageTemplateFormData
}) {
  return (
    <>
      <Head title="ドライバー向け定型文登録" />
      <PageTitle mb="lg">ドライバー向け定型文登録</PageTitle>
      <MessageTemplateForm
        initial={message_template}
        url="/driver_message_templates"
        method="post"
        submitLabel="登録する"
        backHref="/driver_message_templates"
      />
    </>
  )
}
