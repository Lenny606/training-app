import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { eq } from 'drizzle-orm'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { createDb, type DbClient } from '../../db/client'
import { runMigrations } from '../../db/migrate'
import { contentReports, media, plans, users } from '../../db/schema'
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

import { createReport } from './reports'

const report = (token: string | null, body: unknown) =>
  createReport(call('/api/v1/reports', 'POST', token, body))

describe('/api/v1/reports', () => {
  let owner: string
  let other: string
  let ownerId: string
  let uploadDir: string
  const previousDir = process.env.UPLOAD_DIR

  beforeEach(async () => {
    db = createDb(':memory:')
    runMigrations(db)
    resetRateLimits()
    vi.spyOn(console, 'warn').mockImplementation(() => {})
    uploadDir = mkdtempSync(join(tmpdir(), 'reports-'))
    process.env.UPLOAD_DIR = uploadDir
    owner = await registerOwner('owner@example.com')
    other = await registerOwner('other@example.com')
    ownerId = db
      .select()
      .from(users)
      .where(eq(users.email, 'owner@example.com'))
      .get()!.id
    writeFileSync(join(uploadDir, 'file-1.webp'), 'image-bytes')
    db.insert(media)
      .values({
        id: 'media-1',
        userId: ownerId,
        activityId: null,
        fileName: 'file-1.webp',
        originalName: 'Squat (AI Generated).webp',
        mimeType: 'image/webp',
        fileSize: 11,
        createdAt: new Date(),
      })
      .run()
  })

  afterEach(() => {
    vi.restoreAllMocks()
    if (previousDir === undefined) delete process.env.UPLOAD_DIR
    else process.env.UPLOAD_DIR = previousDir
    rmSync(uploadDir, { recursive: true, force: true })
  })

  it('stores the report with its own copy of the image', async () => {
    const res = await report(owner, {
      mediaId: 'media-1',
      reason: 'violent',
      details: ' Blood ',
    })
    expect(res.status).toBe(201)

    db.delete(media).where(eq(media.id, 'media-1')).run()
    const row = db.select().from(contentReports).get()!
    expect(row.id).toBe((await res.json()).id)
    expect(row).toMatchObject({
      userId: ownerId,
      mediaId: 'media-1',
      originalName: 'Squat (AI Generated).webp',
      reason: 'violent',
      details: 'Blood',
    })
    expect(row.image?.toString()).toBe('image-bytes')
  })

  it('accepts a report when the file is gone', async () => {
    rmSync(join(uploadDir, 'file-1.webp'))
    const res = await report(owner, { mediaId: 'media-1', reason: 'other' })
    expect(res.status).toBe(201)
    expect(db.select().from(contentReports).get()?.image).toBeNull()
  })

  it('returns 404 for media of another user', async () => {
    const res = await report(other, { mediaId: 'media-1', reason: 'other' })
    expect(res.status).toBe(404)
    expect(db.select().from(contentReports).all()).toEqual([])
  })

  it('rejects an unknown reason and a missing session', async () => {
    const bad = await report(owner, { mediaId: 'media-1', reason: 'nope' })
    expect(bad.status).toBe(400)
    const anonymous = await report(null, {
      mediaId: 'media-1',
      reason: 'other',
    })
    expect(anonymous.status).toBe(401)
  })

  it('limits repeated reports', async () => {
    for (let i = 0; i < 10; i++) {
      await report(owner, { mediaId: 'media-1', reason: 'other' })
    }
    const res = await report(owner, { mediaId: 'media-1', reason: 'other' })
    expect(res.status).toBe(429)
  })

  it('is deleted with the account', async () => {
    await report(owner, { mediaId: 'media-1', reason: 'other' })
    db.delete(plans).where(eq(plans.ownerId, ownerId)).run()
    db.delete(users).where(eq(users.id, ownerId)).run()
    expect(db.select().from(contentReports).all()).toEqual([])
  })
})
