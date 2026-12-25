import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import fs from 'node:fs'
import path from 'node:path'
import { Route } from './uploads.$filename'
import { signAccessToken } from '../auth/tokens'

process.env.JWT_SECRET = 'test-secret-at-least-16-chars-long'

const testUploadDir = path.resolve(process.cwd(), 'data/test-uploads-serve')

vi.mock('../auth/session', () => ({
  getSessionUser: vi.fn(() => Promise.resolve(null)),
}))

vi.mock('../utils/upload', () => ({
  getUploadDir: () => testUploadDir,
}))

describe('GET /uploads/:filename', () => {
  beforeEach(() => {
    fs.rmSync(testUploadDir, { recursive: true, force: true })
    fs.mkdirSync(testUploadDir, { recursive: true })
    fs.writeFileSync(path.join(testUploadDir, 'clip.mp4'), '0123456789')
  })

  afterEach(() => {
    fs.rmSync(testUploadDir, { recursive: true, force: true })
  })

  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const getHandler = (Route.options.server?.handlers as any)?.GET
  if (!getHandler) throw new Error('GET handler not found on Route options')

  const get = (headers: Record<string, string> = {}) =>
    getHandler({
      request: new Request('http://localhost/uploads/clip.mp4', { headers }),
      params: { filename: 'clip.mp4' },
    }) as Promise<Response>

  it('serves the file to a valid bearer token', async () => {
    const token = await signAccessToken({
      id: 'user-1',
      email: 'a@example.com',
      role: 'user',
    })

    const res = await get({ authorization: `Bearer ${token}` })

    expect(res.status).toBe(200)
    expect(res.headers.get('content-type')).toBe('video/mp4')
    expect(await res.text()).toBe('0123456789')
  })

  it('supports Range requests with a bearer token', async () => {
    const token = await signAccessToken({
      id: 'user-1',
      email: 'a@example.com',
      role: 'user',
    })

    const res = await get({
      authorization: `Bearer ${token}`,
      range: 'bytes=2-4',
    })

    expect(res.status).toBe(206)
    expect(await res.text()).toBe('234')
  })

  it('rejects an invalid bearer and anonymous requests with 401', async () => {
    expect((await get({ authorization: 'Bearer nonsense' })).status).toBe(401)
    expect((await get()).status).toBe(401)
  })
})
