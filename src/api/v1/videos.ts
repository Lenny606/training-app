import { z } from 'zod'
import { ApiError, json, readJson, withUser } from './http'

async function getRepo() {
  const { VideoRepository } =
    await import('../../repositories/video-repository')
  const { runMigrations } = await import('../../db/migrate')

  runMigrations()
  return new VideoRepository()
}

const videoInput = z.object({
  url: z.string().trim().min(1).max(500),
  title: z.string().trim().min(1).max(200),
})
const videoPatch = videoInput.partial()

export function listVideos(request: Request): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const repo = await getRepo()
    return json({ videos: repo.list(user.id) })
  })
}

export function createVideo(request: Request): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const body = videoInput.parse(await readJson(request))
    const repo = await getRepo()
    return json({ video: repo.create(user.id, body) }, 201)
  })
}

export function updateVideo(
  request: Request,
  videoId: string,
): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const patch = videoPatch.parse(await readJson(request))
    const repo = await getRepo()
    const video = repo.update(videoId, user.id, patch)
    if (!video) throw new ApiError(404, 'not_found', 'Video not found.')
    return json({ video })
  })
}

export function deleteVideo(
  request: Request,
  videoId: string,
): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const repo = await getRepo()
    repo.delete(videoId, user.id)
    return json({ id: videoId })
  })
}
