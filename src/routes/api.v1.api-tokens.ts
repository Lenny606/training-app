import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/api-tokens')({
  server: {
    handlers: {
      GET: async ({ request }) => {
        const { listApiTokens } = await import('../api/v1/api-tokens')
        return listApiTokens(request)
      },
      POST: async ({ request }) => {
        const { createApiToken } = await import('../api/v1/api-tokens')
        return createApiToken(request)
      },
    },
  },
})
