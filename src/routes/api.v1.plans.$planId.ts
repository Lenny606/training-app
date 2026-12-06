import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/plans/$planId')({
  server: {
    handlers: {
      GET: async ({ request, params }) => {
        const { getPlan } = await import('../api/v1/plans')
        return getPlan(request, params.planId)
      },
      PATCH: async ({ request, params }) => {
        const { updatePlan } = await import('../api/v1/plans')
        return updatePlan(request, params.planId)
      },
      DELETE: async ({ request, params }) => {
        const { deletePlan } = await import('../api/v1/plans')
        return deletePlan(request, params.planId)
      },
    },
  },
})
