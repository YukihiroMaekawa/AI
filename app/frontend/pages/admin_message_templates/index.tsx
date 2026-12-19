import MessageTemplatesIndex from '../message_templates'

export default function AdminMessageTemplatesIndex(props: {
  message_templates: import('../message_templates').MessageTemplate[]
  pagination: import('../../types').Pagination
}) {
  return (
    <MessageTemplatesIndex
      {...props}
      basePath="/admin_message_templates"
      title="管理者向け定型文"
      screenKey="admin_message_templates"
    />
  )
}
