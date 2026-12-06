import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/auth/register')({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const { register } = await import('../api/v1/auth')
        return register(request)
      },
    },
  },
})
