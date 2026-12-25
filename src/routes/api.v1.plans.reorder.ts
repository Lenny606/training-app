import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/plans/reorder')({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const { reorderPlans } = await import('../api/v1/plans')
        return reorderPlans(request)
      },
    },
  },
})
