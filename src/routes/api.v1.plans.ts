import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/plans')({
  server: {
    handlers: {
      GET: async ({ request }) => {
        const { listPlans } = await import('../api/v1/plans')
        return listPlans(request)
      },
      POST: async ({ request }) => {
        const { createPlan } = await import('../api/v1/plans')
        return createPlan(request)
      },
    },
  },
})
