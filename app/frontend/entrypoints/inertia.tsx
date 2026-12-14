import { createInertiaApp } from '@inertiajs/react'
import { createRoot } from 'react-dom/client'
import { createTheme, MantineProvider } from '@mantine/core'
import '@mantine/core/styles.css'
import '@mantine/dates/styles.css'
import '@mantine/charts/styles.css'
import AppLayout from '../components/AppLayout'
import type { AuthProps } from '../types'

const theme = createTheme({
  primaryColor: 'blue',
  primaryShade: { light: 6, dark: 5 },
  fontFamily: "'Inter', 'Noto Sans JP', ui-sans-serif, system-ui, sans-serif",
  headings: {
    fontFamily: "'Inter', 'Noto Sans JP', ui-sans-serif, system-ui, sans-serif",
    fontWeight: '700',
  },
  defaultRadius: 'lg',
  cursorType: 'pointer',
  shadows: {
    xs: '0 1px 2px rgba(16, 24, 40, 0.05)',
    sm: '0 1px 3px rgba(16, 24, 40, 0.06), 0 1px 2px rgba(16, 24, 40, 0.04)',
    md: '0 4px 8px -2px rgba(16, 24, 40, 0.08), 0 2px 4px -2px rgba(16, 24, 40, 0.04)',
    lg: '0 12px 16px -4px rgba(16, 24, 40, 0.08), 0 4px 6px -2px rgba(16, 24, 40, 0.03)',
    xl: '0 20px 24px -4px rgba(16, 24, 40, 0.08), 0 8px 8px -4px rgba(16, 24, 40, 0.03)',
  },
  components: {
    Paper: { defaultProps: { shadow: 'xs' } },
    Card: { defaultProps: { shadow: 'xs' } },
    Button: { defaultProps: { radius: 'md' } },
  },
})

void createInertiaApp({
  pages: '../pages',

  setup({ el, App, props }) {
    createRoot(el!).render(
      <MantineProvider theme={theme} defaultColorScheme="auto">
        <AppLayout
          initialAuth={(props.initialPage.props as { auth?: AuthProps }).auth}
          initialFlash={props.initialPage.flash}
        >
          <App {...props} />
        </AppLayout>
      </MantineProvider>,
    )
  },

  serverHead: true,

  title: (title) => title || 'Ai',

  strictMode: true,

  defaults: {
    form: {
      forceIndicesArrayFormatInFormData: false,
      withAllErrors: true,
    },
    visitOptions: () => {
      return { queryStringArrayFormat: 'brackets' }
    },
  },
}).catch((error) => {
  // This ensures this entrypoint is only loaded on Inertia pages
  // by checking for the presence of the root element (#app by default).
  // Feel free to remove this `catch` if you don't need it.
  if (document.getElementById('app')) {
    throw error
  } else {
    console.error(
      'Missing root element.\n\n' +
        'If you see this error, it probably means you loaded Inertia.js on non-Inertia pages.\n' +
        'Consider moving <%= vite_typescript_tag "inertia.tsx" %> to the Inertia-specific layout instead.',
    )
  }
})
