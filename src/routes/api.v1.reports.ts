import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/reports')({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const { createReport } = await import('../api/v1/reports')
        return createReport(request)
      },
    },
  },
})
