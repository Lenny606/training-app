import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/auth/delete-account')({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const { deleteAccount } = await import('../api/v1/auth')
        return deleteAccount(request)
      },
    },
  },
})
