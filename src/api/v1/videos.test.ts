import { beforeEach, describe, expect, it, vi } from 'vitest'
import { createDb, type DbClient } from '../../db/client'
import { runMigrations } from '../../db/migrate'
import { resetRateLimits } from '../../auth/rate-limit'
import { call, registerOwner } from './test-helpers'

process.env.JWT_SECRET = 'test-secret-at-least-16-chars-long'

let db: DbClient
vi.mock('../../db/client', async (importOriginal) => {
  const actual = await importOriginal<typeof import('../../db/client')>()
  return { ...actual, getDb: () => db }
})

vi.mock('../../auth/session', () => ({
  getSessionUser: vi.fn(() => Promise.resolve(null)),
}))

vi.mock('@tanstack/react-start/server', () => ({
  getRequestIP: () => '203.0.113.7',
}))

import { createVideo, deleteVideo, listVideos, updateVideo } from './videos'

const YT = 'https://www.youtube.com/watch?v=dQw4w9WgXcQ'

describe('/api/v1/videos', () => {
  let owner: string
  let other: string

  beforeEach(async () => {
    db = createDb(':memory:')
    runMigrations(db)
    resetRateLimits()
    owner = await registerOwner('owner@example.com')
    other = await registerOwner('other@example.com')
  })

  it('creates, lists, patches and deletes a video', async () => {
    const created = await createVideo(
      call('/api/v1/videos', 'POST', owner, { url: YT, title: ' Intro ' }),
    )
    expect(created.status).toBe(201)
    const { video } = await created.json()
    expect(video.youtubeId).toBe('dQw4w9WgXcQ')
    expect(video.title).toBe('Intro')

    const list = await (
      await listVideos(call('/api/v1/videos', 'GET', owner))
    ).json()
    expect(list.videos).toHaveLength(1)

    const patched = await updateVideo(
      call(`/api/v1/videos/${video.id}`, 'PATCH', owner, { title: 'Renamed' }),
      video.id,
    )
    expect(patched.status).toBe(200)
    expect((await patched.json()).video.title).toBe('Renamed')

    const removed = await deleteVideo(
      call(`/api/v1/videos/${video.id}`, 'DELETE', owner),
      video.id,
    )
    expect(await removed.json()).toEqual({ id: video.id })
    const after = await (
      await listVideos(call('/api/v1/videos', 'GET', owner))
    ).json()
    expect(after.videos).toEqual([])
  })

  it('rejects a non-YouTube URL and an empty title with 400', async () => {
    const badUrl = await createVideo(
      call('/api/v1/videos', 'POST', owner, {
        url: 'https://example.com/x',
        title: 'T',
      }),
    )
    expect(badUrl.status).toBe(400)
    expect((await badUrl.json()).error.code).toBe('validation')

    const noTitle = await createVideo(
      call('/api/v1/videos', 'POST', owner, { url: YT, title: '  ' }),
    )
    expect(noTitle.status).toBe(400)
  })

  it('returns 404 when patching another user video and keeps it untouched', async () => {
    const { video } = await (
      await createVideo(
        call('/api/v1/videos', 'POST', owner, { url: YT, title: 'Mine' }),
      )
    ).json()

    const res = await updateVideo(
      call(`/api/v1/videos/${video.id}`, 'PATCH', other, { title: 'Hacked' }),
      video.id,
    )
    expect(res.status).toBe(404)

    await deleteVideo(
      call(`/api/v1/videos/${video.id}`, 'DELETE', other),
      video.id,
    )
    const list = await (
      await listVideos(call('/api/v1/videos', 'GET', owner))
    ).json()
    expect(list.videos[0].title).toBe('Mine')
  })

  it('requires authentication', async () => {
    const res = await listVideos(call('/api/v1/videos', 'GET', null))
    expect(res.status).toBe(401)
  })
})
