import { createInertiaApp } from '@inertiajs/react'
import { createRoot } from 'react-dom/client'
import { createTheme, MantineProvider } from '@mantine/core'
import '@mantine/core/styles.css'
import '@mantine/dates/styles.css'
import AppLayout from '../components/AppLayout'

const theme = createTheme({
  primaryColor: 'indigo',
  fontFamily: "'Inter', 'Noto Sans JP', ui-sans-serif, system-ui, sans-serif",
  headings: {
    fontFamily: "'Inter', 'Noto Sans JP', ui-sans-serif, system-ui, sans-serif",
  },
  defaultRadius: 'md',
})

void createInertiaApp({
  pages: "../pages",

  setup({ el, App, props }) {
    createRoot(el!).render(
      <MantineProvider theme={theme}>
        <AppLayout>
          <App {...props} />
        </AppLayout>
      </MantineProvider>,
    )
  },

  serverHead: true,

  title: (title) => title || "Ai",

  strictMode: true,

  defaults: {
    form: {
      forceIndicesArrayFormatInFormData: false,
      withAllErrors: true,
    },
    visitOptions: () => {
      return { queryStringArrayFormat: "brackets" }
    },
  },
}).catch((error) => {
  // This ensures this entrypoint is only loaded on Inertia pages
  // by checking for the presence of the root element (#app by default).
  // Feel free to remove this `catch` if you don't need it.
  if (document.getElementById("app")) {
    throw error
  } else {
    console.error(
      "Missing root element.\n\n" +
      "If you see this error, it probably means you loaded Inertia.js on non-Inertia pages.\n" +
      'Consider moving <%= vite_typescript_tag "inertia.tsx" %> to the Inertia-specific layout instead.',
    )
  }
})
