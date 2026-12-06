import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/chat/models')({
  server: {
    handlers: {
      GET: async ({ request }) => {
        const { listChatModels } = await import('../api/v1/chat-models')
        return listChatModels(request)
      },
    },
  },
})
