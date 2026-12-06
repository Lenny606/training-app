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

import { createApiToken, listApiTokens, revokeApiToken } from './api-tokens'
import { ApiTokenRepository } from '../../repositories/api-token-repository'

describe('/api/v1/api-tokens', () => {
  let owner: string

  beforeEach(async () => {
    db = createDb(':memory:')
    runMigrations(db)
    resetRateLimits()
    owner = await registerOwner('owner@example.com')
  })

  it('returns the plaintext tap_ token once and never in the list', async () => {
    const created = await createApiToken(
      call('/api/v1/api-tokens', 'POST', owner, { name: ' Claude Code ' }),
    )
    expect(created.status).toBe(201)
    const { id, token } = await created.json()
    expect(token).toMatch(/^tap_/)

    const listRes = await listApiTokens(
      call('/api/v1/api-tokens', 'GET', owner),
    )
    const text = await listRes.text()
    expect(text).not.toContain(token)
    const { tokens } = JSON.parse(text)
    expect(tokens).toHaveLength(1)
    expect(tokens[0]).toMatchObject({
      id,
      name: 'Claude Code',
      lastUsedAt: null,
    })
  })

  it('stops authenticating a token after DELETE', async () => {
    const { id, token } = await (
      await createApiToken(
        call('/api/v1/api-tokens', 'POST', owner, { name: 'CI' }),
      )
    ).json()
    const repo = new ApiTokenRepository(db)
    expect(repo.authenticate(token)).not.toBeNull()

    const res = await revokeApiToken(
      call(`/api/v1/api-tokens/${id}`, 'DELETE', owner),
      id,
    )
    expect(res.status).toBe(200)
    expect(await res.json()).toEqual({ id })
    expect(repo.authenticate(token)).toBeNull()

    const { tokens } = await (
      await listApiTokens(call('/api/v1/api-tokens', 'GET', owner))
    ).json()
    expect(tokens).toEqual([])
  })

  it('rejects an invalid name with 400 and anonymous callers with 401', async () => {
    const bad = await createApiToken(
      call('/api/v1/api-tokens', 'POST', owner, { name: '' }),
    )
    expect(bad.status).toBe(400)

    const anon = await listApiTokens(call('/api/v1/api-tokens', 'GET', null))
    expect(anon.status).toBe(401)
  })

  it('does not accept a tap_ token as a bearer on /api/v1', async () => {
    const { token } = await (
      await createApiToken(
        call('/api/v1/api-tokens', 'POST', owner, { name: 'CI' }),
      )
    ).json()
    const res = await listApiTokens(call('/api/v1/api-tokens', 'GET', token))
    expect(res.status).toBe(401)
  })
})
