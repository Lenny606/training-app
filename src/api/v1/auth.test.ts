import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { eq } from 'drizzle-orm'
import { createDb, type DbClient } from '../../db/client'
import { runMigrations } from '../../db/migrate'
import { media, plans, refreshTokens, users } from '../../db/schema'
import { SqliteRefreshTokenStore } from '../../repositories/sqlite-refresh-token-store'
import { resetRateLimits } from '../../auth/rate-limit'
import { verifyRefreshToken } from '../../auth/tokens'
import type { PublicUser } from '../../domain/users'
import { deleteAccount, login, logout, me, refresh, register } from './auth'
import { json, withUser } from './http'

process.env.JWT_SECRET = 'test-secret-at-least-16-chars-long'

let db: DbClient
vi.mock('../../db/client', async (importOriginal) => {
  const actual = await importOriginal<typeof import('../../db/client')>()
  return { ...actual, getDb: () => db }
})

let sessionUser: PublicUser | null = null
vi.mock('../../auth/session', () => ({
  getSessionUser: vi.fn(() => Promise.resolve(sessionUser)),
}))

let refreshCookie: string | null = null
const setAuthCookies = vi.fn()
const clearAuthCookies = vi.fn()
vi.mock('../../auth/cookies', () => ({
  setAuthCookies: (...args: unknown[]) => setAuthCookies(...args),
  clearAuthCookies: () => clearAuthCookies(),
  readRefreshCookie: () => refreshCookie,
}))

vi.mock('@tanstack/react-start/server', () => ({
  getRequestIP: () => '203.0.113.7',
}))

const PASSWORD = 'correct-horse-battery'

function post(
  path: string,
  body: unknown,
  headers: Record<string, string> = {},
): Request {
  return new Request(`http://localhost${path}`, {
    method: 'POST',
    headers: { 'content-type': 'application/json', ...headers },
    body: JSON.stringify(body),
  })
}

async function registerToken(email = 'owner@example.com') {
  const res = await register(
    post('/api/v1/auth/register', {
      email,
      password: PASSWORD,
      transport: 'token',
    }),
  )
  return { res, body: await res.json() }
}

describe('/api/v1/auth', () => {
  beforeEach(() => {
    db = createDb(':memory:')
    runMigrations(db)
    resetRateLimits()
    sessionUser = null
    refreshCookie = null
    setAuthCookies.mockClear()
    clearAuthCookies.mockClear()
  })

  describe('delete-account', () => {
    const remove = (body: unknown, headers?: Record<string, string>) =>
      deleteAccount(post('/api/v1/auth/delete-account', body, headers))

    function addUpload(userId: string, id: string, fileName: string) {
      db.insert(media)
        .values({
          id,
          userId,
          fileName,
          originalName: fileName,
          mimeType: 'image/webp',
          fileSize: 1,
          createdAt: new Date(),
        })
        .run()
    }

    it('removes the user, their data and files, and nobody else', async () => {
      const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'apex-uploads-'))
      vi.stubEnv('UPLOAD_DIR', dir)
      try {
        const { body: owner } = await registerToken('owner@example.com')
        const { body: other } = await registerToken('other@example.com')
        for (const name of ['mine.webp', 'shared.webp', 'other.webp']) {
          fs.writeFileSync(path.join(dir, name), 'x')
        }
        addUpload(owner.user.id, 'm1', 'mine.webp')
        addUpload(owner.user.id, 'm2', 'shared.webp')
        addUpload(other.user.id, 'm3', 'shared.webp')
        addUpload(other.user.id, 'm4', 'other.webp')

        const res = await remove({
          email: 'Owner@Example.com',
          password: PASSWORD,
        })

        expect(res.status).toBe(200)
        expect(fs.readdirSync(dir).sort()).toEqual([
          'other.webp',
          'shared.webp',
        ])
        expect(
          db
            .select()
            .from(users)
            .all()
            .map((u) => u.email),
        ).toEqual(['other@example.com'])
        const planOwners = db.select().from(plans).all()
        expect(planOwners.length).toBeGreaterThan(0)
        expect(planOwners.every((p) => p.ownerId === other.user.id)).toBe(true)
        expect(
          db
            .select()
            .from(refreshTokens)
            .where(eq(refreshTokens.userId, owner.user.id))
            .all(),
        ).toEqual([])
      } finally {
        vi.unstubAllEnvs()
        fs.rmSync(dir, { recursive: true, force: true })
      }
    })

    it('keeps the account when the password is wrong', async () => {
      await registerToken()
      const res = await remove({
        email: 'owner@example.com',
        password: 'not-the-password',
      })

      expect(res.status).toBe(401)
      expect(db.select().from(users).all()).toHaveLength(1)
    })

    it('rejects a foreign origin', async () => {
      await registerToken()
      const res = await remove(
        { email: 'owner@example.com', password: PASSWORD },
        { origin: 'https://evil.example' },
      )

      expect(res.status).toBe(403)
      expect(db.select().from(users).all()).toHaveLength(1)
    })

    it('clears the cookies of a web session', async () => {
      await registerToken()
      refreshCookie = 'some-token'
      await remove({ email: 'owner@example.com', password: PASSWORD })
      expect(clearAuthCookies).toHaveBeenCalled()
    })
  })

  describe('register', () => {
    it('returns 201 with a token pair and clones the default plans', async () => {
      const { res, body } = await registerToken('New@Example.com')

      expect(res.status).toBe(201)
      expect(body.user.email).toBe('new@example.com')
      expect(body.accessToken).toEqual(expect.any(String))
      expect(body.refreshToken).toEqual(expect.any(String))
      expect(body.accessTokenExpiresAt).toEqual(expect.any(String))
      expect(body.refreshTokenExpiresAt).toEqual(expect.any(String))
      expect(body.jti).toBeUndefined()

      const owned = db
        .select()
        .from(plans)
        .where(eq(plans.ownerId, body.user.id))
        .all()
      expect(owned.length).toBeGreaterThan(0)
    })

    it('rejects a duplicate e-mail with 409', async () => {
      await registerToken()
      const { res, body } = await registerToken()

      expect(res.status).toBe(409)
      expect(body.error.code).toBe('conflict')
    })

    it('rejects a short password with 400 validation', async () => {
      const res = await register(
        post('/api/v1/auth/register', {
          email: 'a@example.com',
          password: 'short',
          transport: 'token',
        }),
      )
      const body = await res.json()

      expect(res.status).toBe(400)
      expect(body.error.code).toBe('validation')
      expect(body.error.issues).toBeInstanceOf(Array)
    })

    it('sets cookies instead of returning tokens for the cookie transport', async () => {
      const res = await register(
        post('/api/v1/auth/register', {
          email: 'cookie@example.com',
          password: PASSWORD,
          transport: 'cookie',
        }),
      )
      const body = await res.json()

      expect(res.status).toBe(201)
      expect(body.accessToken).toBeUndefined()
      expect(body.refreshToken).toBeUndefined()
      expect(setAuthCookies).toHaveBeenCalledOnce()
    })

    it('rate limits after 5 attempts per IP', async () => {
      for (let i = 0; i < 5; i++) await registerToken(`u${i}@example.com`)
      const { res, body } = await registerToken('u6@example.com')

      expect(res.status).toBe(429)
      expect(body.error.code).toBe('rate_limited')
    })
  })

  describe('login', () => {
    it('returns a token pair for valid credentials', async () => {
      await registerToken()
      const res = await login(
        post('/api/v1/auth/login', {
          email: 'OWNER@example.com',
          password: PASSWORD,
          transport: 'token',
        }),
      )
      const body = await res.json()

      expect(res.status).toBe(200)
      expect(body.user.email).toBe('owner@example.com')
      expect(body.accessToken).toEqual(expect.any(String))
      expect(body.refreshToken).toEqual(expect.any(String))
    })

    it('gives the same 401 for a wrong password and an unknown e-mail', async () => {
      await registerToken()
      const wrongPassword = await login(
        post('/api/v1/auth/login', {
          email: 'owner@example.com',
          password: 'wrong-password',
          transport: 'token',
        }),
      )
      const unknownEmail = await login(
        post('/api/v1/auth/login', {
          email: 'nobody@example.com',
          password: PASSWORD,
          transport: 'token',
        }),
      )

      expect(wrongPassword.status).toBe(401)
      expect(unknownEmail.status).toBe(401)
      expect(await wrongPassword.json()).toEqual(await unknownEmail.json())
    })
  })

  describe('refresh', () => {
    it('rotates the pair and deactivates the old jti', async () => {
      const { body: first } = await registerToken()
      const oldJti = (await verifyRefreshToken(first.refreshToken))!.jti

      const res = await refresh(
        post('/api/v1/auth/refresh', {
          transport: 'token',
          refreshToken: first.refreshToken,
        }),
      )
      const second = await res.json()

      expect(res.status).toBe(200)
      expect(second.refreshToken).not.toBe(first.refreshToken)
      expect(second.user.id).toBe(first.user.id)

      const store = new SqliteRefreshTokenStore(db)
      expect(await store.isActive(oldJti)).toBe(false)
      const newJti = (await verifyRefreshToken(second.refreshToken))!.jti
      expect(await store.isActive(newJti)).toBe(true)
    })

    it('treats reuse of a rotated token as theft and revokes every session', async () => {
      const { body: first } = await registerToken()
      const rotated = await (
        await refresh(
          post('/api/v1/auth/refresh', {
            transport: 'token',
            refreshToken: first.refreshToken,
          }),
        )
      ).json()

      const reuse = await refresh(
        post('/api/v1/auth/refresh', {
          transport: 'token',
          refreshToken: first.refreshToken,
        }),
      )

      expect(reuse.status).toBe(401)
      const newJti = (await verifyRefreshToken(rotated.refreshToken))!.jti
      expect(await new SqliteRefreshTokenStore(db).isActive(newJti)).toBe(false)
    })

    it('returns 401 when no token is presented', async () => {
      const res = await refresh(
        post('/api/v1/auth/refresh', { transport: 'token' }),
      )
      expect(res.status).toBe(401)
    })

    it('rotates from the refresh cookie for the cookie transport', async () => {
      const { body: first } = await registerToken()
      refreshCookie = first.refreshToken

      const res = await refresh(
        post('/api/v1/auth/refresh', { transport: 'cookie' }),
      )
      const body = await res.json()

      expect(res.status).toBe(200)
      expect(body.user.id).toBe(first.user.id)
      expect(body.refreshToken).toBeUndefined()
      expect(setAuthCookies).toHaveBeenCalledOnce()
    })

    it('clears the cookies when the cookie refresh fails', async () => {
      refreshCookie = 'garbage'
      const res = await refresh(
        post('/api/v1/auth/refresh', { transport: 'cookie' }),
      )

      expect(res.status).toBe(401)
      expect(clearAuthCookies).toHaveBeenCalledOnce()
    })
  })

  describe('logout', () => {
    it('revokes the jti so a later refresh fails', async () => {
      const { body: first } = await registerToken()
      const jti = (await verifyRefreshToken(first.refreshToken))!.jti

      const out = await logout(
        post('/api/v1/auth/logout', { refreshToken: first.refreshToken }),
      )
      expect(out.status).toBe(200)
      expect(await out.json()).toEqual({ ok: true })
      expect(await new SqliteRefreshTokenStore(db).isActive(jti)).toBe(false)

      const again = await refresh(
        post('/api/v1/auth/refresh', {
          transport: 'token',
          refreshToken: first.refreshToken,
        }),
      )
      expect(again.status).toBe(401)
    })

    it('is a silent no-op for an invalid token', async () => {
      const res = await logout(
        post('/api/v1/auth/logout', { refreshToken: 'garbage' }),
      )
      expect(res.status).toBe(200)
    })

    it('revokes the cookie token and clears the cookies', async () => {
      const { body: first } = await registerToken()
      refreshCookie = first.refreshToken
      const jti = (await verifyRefreshToken(first.refreshToken))!.jti

      const res = await logout(post('/api/v1/auth/logout', {}))

      expect(res.status).toBe(200)
      expect(await new SqliteRefreshTokenStore(db).isActive(jti)).toBe(false)
      expect(clearAuthCookies).toHaveBeenCalledOnce()
    })
  })

  describe('GET /api/v1/me', () => {
    const get = (headers: Record<string, string> = {}) =>
      new Request('http://localhost/api/v1/me', { headers })

    it('returns the user for a valid bearer', async () => {
      const { body } = await registerToken()
      const res = await me(get({ authorization: `Bearer ${body.accessToken}` }))

      expect(res.status).toBe(200)
      expect(await res.json()).toEqual({ user: body.user })
    })

    it('returns 401 without auth', async () => {
      const res = await me(get())

      expect(res.status).toBe(401)
      expect((await res.json()).error.code).toBe('unauthorized')
      expect(res.headers.get('www-authenticate')).toBeNull()
    })

    it('returns 401 with invalid_token for a bad bearer', async () => {
      const res = await me(get({ authorization: 'Bearer not-a-jwt' }))

      expect(res.status).toBe(401)
      expect(res.headers.get('www-authenticate')).toBe(
        'Bearer error="invalid_token"',
      )
    })
  })

  describe('CSRF', () => {
    const user: PublicUser = { id: 'user-1', email: 'a@b.cz', role: 'user' }
    const mutate = (headers: Record<string, string>) =>
      new Request('http://localhost/api/v1/anything', {
        method: 'POST',
        headers,
      })

    it('rejects a cookie-authenticated POST from a foreign origin', async () => {
      sessionUser = user
      const res = await withUser(
        mutate({ origin: 'https://evil.example' }),
        async () => json({ ok: true }),
      )

      expect(res.status).toBe(403)
      expect((await res.json()).error.code).toBe('forbidden')
    })

    it('accepts a cookie-authenticated POST from the same origin', async () => {
      sessionUser = user
      const res = await withUser(
        mutate({ origin: 'http://localhost' }),
        async () => json({ ok: true }),
      )
      expect(res.status).toBe(200)
    })

    it('lets a bearer POST through regardless of origin', async () => {
      const { body } = await registerToken()
      const res = await withUser(
        mutate({
          origin: 'https://evil.example',
          authorization: `Bearer ${body.accessToken}`,
        }),
        async () => json({ ok: true }),
      )
      expect(res.status).toBe(200)
    })

    it('rejects cookie transport login from a foreign origin', async () => {
      const res = await login(
        post(
          '/api/v1/auth/login',
          { email: 'a@b.cz', password: PASSWORD, transport: 'cookie' },
          { origin: 'https://evil.example' },
        ),
      )
      expect(res.status).toBe(403)
    })
  })
})
