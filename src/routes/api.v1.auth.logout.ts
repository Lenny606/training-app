import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/auth/logout')({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const { logout } = await import('../api/v1/auth')
        return logout(request)
      },
    },
  },
})
