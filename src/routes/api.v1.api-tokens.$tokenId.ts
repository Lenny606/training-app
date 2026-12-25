import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/api-tokens/$tokenId')({
  server: {
    handlers: {
      DELETE: async ({ request, params }) => {
        const { revokeApiToken } = await import('../api/v1/api-tokens')
        return revokeApiToken(request, params.tokenId)
      },
    },
  },
})
