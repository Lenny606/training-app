import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/api/v1/videos/$videoId')({
  server: {
    handlers: {
      PATCH: async ({ request, params }) => {
        const { updateVideo } = await import('../api/v1/videos')
        return updateVideo(request, params.videoId)
      },
      DELETE: async ({ request, params }) => {
        const { deleteVideo } = await import('../api/v1/videos')
        return deleteVideo(request, params.videoId)
      },
    },
  },
})
