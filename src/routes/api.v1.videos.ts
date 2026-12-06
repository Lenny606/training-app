import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/videos')({
  server: {
    handlers: {
      GET: async ({ request }) => {
        const { listVideos } = await import('../api/v1/videos')
        return listVideos(request)
      },
      POST: async ({ request }) => {
        const { createVideo } = await import('../api/v1/videos')
        return createVideo(request)
      },
    },
  },
})
