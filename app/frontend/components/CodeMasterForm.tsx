import { useMasterForm } from '../lib/useMasterForm'
import CodeMasterFormView, { type CodeMasterFormData } from './CodeMasterFormView'

export default function CodeMasterForm({
  initial,
  url,
  method,
  submitLabel,
  codeReadOnly,
  path,
  resourceLabel,
}: {
  initial: CodeMasterFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
  codeReadOnly?: boolean
  path: string
  resourceLabel: string
}) {
  const { data, errors, processing, submit, onFieldChange } = useMasterForm(initial, url, method)

  return (
    <CodeMasterFormView
      data={data}
      errors={errors}
      processing={processing}
      submitLabel={submitLabel}
      codeReadOnly={codeReadOnly}
      path={path}
      resourceLabel={resourceLabel}
      onFieldChange={onFieldChange}
      onSubmit={submit}
    />
  )
}
