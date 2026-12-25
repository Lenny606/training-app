import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/auth/refresh')({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const { refresh } = await import('../api/v1/auth')
        return refresh(request)
      },
    },
  },
})
