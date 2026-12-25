import { z } from 'zod'
import { checkRateLimit } from '../../auth/rate-limit'
import { ApiError, json, readJson, withUser } from './http'

const RATE_WINDOW_MS = 60_000
const MAX_IMAGE_BYTES = 5 * 1024 * 1024

const reportInput = z.object({
  mediaId: z.string().min(1).max(100),
  reason: z.enum(['sexual', 'violent', 'hateful', 'misleading', 'other']),
  details: z.string().trim().max(1000).optional(),
})

async function readUpload(fileName: string): Promise<Buffer | null> {
  const { readFile } = await import('node:fs/promises')
  const path = await import('node:path')
  const { getUploadDir } = await import('../../utils/upload')
  try {
    return await readFile(path.join(getUploadDir(), path.basename(fileName)))
  } catch {
    return null
  }
}

export function createReport(request: Request): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const body = reportInput.parse(await readJson(request))
    if (!checkRateLimit(`report:${user.id}`, 10, RATE_WINDOW_MS)) {
      throw new ApiError(
        429,
        'rate_limited',
        'Too many reports. Please try again later.',
      )
    }

    const { and, eq } = await import('drizzle-orm')
    const { getDb } = await import('../../db/client')
    const { runMigrations } = await import('../../db/migrate')
    const { contentReports, media } = await import('../../db/schema')
    const { createId } = await import('../../utils/id')

    runMigrations()
    const db = getDb()
    const reported = db
      .select()
      .from(media)
      .where(and(eq(media.id, body.mediaId), eq(media.userId, user.id)))
      .get()
    if (!reported) throw new ApiError(404, 'not_found', 'Image not found.')

    const image =
      reported.fileSize <= MAX_IMAGE_BYTES
        ? await readUpload(reported.fileName)
        : null
    const id = createId('report')
    db.insert(contentReports)
      .values({
        id,
        userId: user.id,
        mediaId: reported.id,
        originalName: reported.originalName,
        mimeType: reported.mimeType,
        image,
        reason: body.reason,
        details: body.details || null,
        createdAt: new Date(),
      })
      .run()
    console.warn(`[reports] new content report ${id} (${body.reason})`)
    return json({ id }, 201)
  })
}
