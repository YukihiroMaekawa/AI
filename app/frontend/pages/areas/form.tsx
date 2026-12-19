import { useMasterForm } from '../../lib/useMasterForm'
import AreaFormView, { AreaFormData, AreaComponentFormData } from './formView'

export type { AreaFormData } from './formView'

export default function AreaForm({
  initial,
  url,
  method,
  submitLabel,
}: {
  initial: AreaFormData
  url: string
  method: 'post' | 'patch'
  submitLabel: string
}) {
  const { data, errors, processing, submit, setData } = useMasterForm(initial, url, method)

  const updateComponents = (components: AreaComponentFormData[]) =>
    setData('area_components_attributes', components)

  return (
    <AreaFormView
      data={data}
      errors={errors}
      processing={processing}
      submitLabel={submitLabel}
      onNameChange={(value) => setData('name', value)}
      onComponentChange={(index, field, value) =>
        updateComponents(
          data.area_components_attributes.map((component, row) =>
            row === index ? { ...component, [field]: value } : component,
          ),
        )
      }
      onAddComponent={() =>
        updateComponents([...data.area_components_attributes, { prefecture: '', municipality: '' }])
      }
      onRemoveComponent={(index) => {
        const component = data.area_components_attributes[index]
        updateComponents(
          component.id
            ? data.area_components_attributes.map((item, row) =>
                row === index ? { ...item, _destroy: true } : item,
              )
            : data.area_components_attributes.filter((_item, row) => row !== index),
        )
      }}
      onSubmit={submit}
    />
  )
}
