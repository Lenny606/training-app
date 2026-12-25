import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/auth/login')({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const { login } = await import('../api/v1/auth')
        return login(request)
      },
    },
  },
})
