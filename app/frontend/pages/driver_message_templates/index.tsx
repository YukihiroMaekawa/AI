import MessageTemplatesIndex from '../message_templates'

export default function DriverMessageTemplatesIndex(props: {
  message_templates: import('../message_templates').MessageTemplate[]
  pagination: import('../../types').Pagination
}) {
  return (
    <MessageTemplatesIndex
      {...props}
      basePath="/driver_message_templates"
      title="ドライバー向け定型文"
      screenKey="driver_message_templates"
    />
  )
}
