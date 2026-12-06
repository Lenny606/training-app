import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/me')({
  server: {
    handlers: {
      GET: async ({ request }) => {
        const { me } = await import('../api/v1/auth')
        return me(request)
      },
    },
  },
})
