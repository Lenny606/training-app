import { z } from 'zod'
import { json, readJson, withUser } from './http'

async function getRepo() {
  const { ApiTokenRepository } =
    await import('../../repositories/api-token-repository')
  const { runMigrations } = await import('../../db/migrate')

  runMigrations()
  return new ApiTokenRepository()
}

const createBody = z.object({ name: z.string().trim().min(1).max(64) })

export function listApiTokens(request: Request): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const repo = await getRepo()
    return json({ tokens: repo.listForUser(user.id) })
  })
}

/** The plaintext token is in this response only; just its hash is stored. */
export function createApiToken(request: Request): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const body = createBody.parse(await readJson(request))
    const repo = await getRepo()
    return json(repo.create(user.id, body.name), 201)
  })
}

export function revokeApiToken(
  request: Request,
  tokenId: string,
): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const repo = await getRepo()
    repo.revoke(tokenId, user.id)
    return json({ id: tokenId })
  })
}
