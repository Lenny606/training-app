import { z } from 'zod'
import {
  authenticateUser,
  deleteAccount as deleteUserAccount,
  issueTokenPair,
  registerUser,
  revokeRefreshToken,
  rotateRefreshToken,
  type AuthServiceDeps,
  type TokenPair,
} from '../../auth/auth-service'
import {
  clearAuthCookies,
  readRefreshCookie,
  setAuthCookies,
} from '../../auth/cookies'
import { checkRateLimit } from '../../auth/rate-limit'
import { loginSchema, registerSchema } from '../../auth/validation'
import type { PublicUser } from '../../domain/users'
import {
  ApiError,
  json,
  readJson,
  requireSameOrigin,
  safely,
  withUser,
} from './http'

const transportSchema = z.enum(['token', 'cookie'])
const registerBody = registerSchema.extend({ transport: transportSchema })
const loginBody = loginSchema.extend({ transport: transportSchema })
const refreshBody = z.object({
  transport: transportSchema,
  refreshToken: z.string().optional(),
})
const logoutBody = z.object({ refreshToken: z.string().optional() })

const RATE_WINDOW_MS = 60_000

// Server-only modules are loaded lazily, same as the server functions.
async function getAuthDeps(): Promise<AuthServiceDeps> {
  const { getDb } = await import('../../db/client')
  const { runMigrations } = await import('../../db/migrate')
  const { SqliteUserRepository } =
    await import('../../repositories/sqlite-user-repository')
  const { SqliteRefreshTokenStore } =
    await import('../../repositories/sqlite-refresh-token-store')

  const db = getDb()
  runMigrations(db) // idempotent
  return {
    db,
    users: new SqliteUserRepository(db),
    refreshStore: new SqliteRefreshTokenStore(db),
  }
}

// Same keys as the server functions so both entry points share one budget.
async function enforceRateLimit(prefix: string, limit: number): Promise<void> {
  const { getRequestIP } = await import('@tanstack/react-start/server')
  const key = `${prefix}:${getRequestIP() ?? 'unknown'}`
  if (!checkRateLimit(key, limit, RATE_WINDOW_MS)) {
    throw new ApiError(
      429,
      'rate_limited',
      'Too many attempts. Please try again later.',
    )
  }
}

function tokenBody(user: PublicUser, pair: TokenPair) {
  return {
    user,
    accessToken: pair.accessToken,
    accessTokenExpiresAt: pair.accessTokenExpiresAt,
    refreshToken: pair.refreshToken,
    refreshTokenExpiresAt: pair.refreshTokenExpiresAt,
  }
}

async function respondWithSession(
  deps: AuthServiceDeps,
  user: PublicUser,
  transport: 'token' | 'cookie',
  status: number,
): Promise<Response> {
  const pair = await issueTokenPair(deps, user)
  if (transport === 'cookie') {
    setAuthCookies(pair.accessToken, pair.refreshToken)
    return json({ user }, status)
  }
  return json(tokenBody(user, pair), status)
}

export function register(request: Request): Promise<Response> {
  return safely(async () => {
    const body = registerBody.parse(await readJson(request))
    if (body.transport === 'cookie') requireSameOrigin(request)
    await enforceRateLimit('register', 5)

    const deps = await getAuthDeps()
    const user = await registerUser(deps, body)
    return respondWithSession(deps, user, body.transport, 201)
  })
}

export function login(request: Request): Promise<Response> {
  return safely(async () => {
    const body = loginBody.parse(await readJson(request))
    if (body.transport === 'cookie') requireSameOrigin(request)
    await enforceRateLimit('login', 10)

    const deps = await getAuthDeps()
    const user = await authenticateUser(deps, body)
    return respondWithSession(deps, user, body.transport, 200)
  })
}

export function refresh(request: Request): Promise<Response> {
  return safely(async () => {
    const body = refreshBody.parse(await readJson(request))
    const viaCookie = body.transport === 'cookie'
    if (viaCookie) requireSameOrigin(request)
    await enforceRateLimit('refresh', 30)

    const presented = viaCookie ? readRefreshCookie() : body.refreshToken
    if (!presented) {
      throw new ApiError(401, 'unauthorized', 'Not authenticated.')
    }

    try {
      const { user, pair } = await rotateRefreshToken(
        await getAuthDeps(),
        presented,
      )
      if (viaCookie) {
        setAuthCookies(pair.accessToken, pair.refreshToken)
        return json({ user })
      }
      return json(tokenBody(user, pair))
    } catch (error) {
      if (viaCookie) clearAuthCookies()
      throw error
    }
  })
}

export function logout(request: Request): Promise<Response> {
  return safely(async () => {
    const body = logoutBody.parse(await readJson(request))
    if (body.refreshToken) {
      await revokeRefreshToken(await getAuthDeps(), body.refreshToken)
      return json({ ok: true })
    }

    requireSameOrigin(request)
    const cookieToken = readRefreshCookie()
    if (cookieToken) {
      await revokeRefreshToken(await getAuthDeps(), cookieToken)
    }
    clearAuthCookies()
    return json({ ok: true })
  })
}

async function removeUploads(fileNames: string[]): Promise<void> {
  if (fileNames.length === 0) return
  const fs = await import('node:fs/promises')
  const path = await import('node:path')
  const { getUploadDir } = await import('../../utils/upload')
  const dir = getUploadDir()
  const results = await Promise.allSettled(
    fileNames.map((name) =>
      fs.rm(path.join(dir, path.basename(name)), { force: true }),
    ),
  )
  const failed = results.filter((r) => r.status === 'rejected').length
  if (failed > 0) {
    console.error(`[api/v1] account deletion left ${failed} upload(s) on disk`)
  }
}

/**
 * Authenticates by credentials instead of the session, so the public web page
 * works for people who no longer have the app.
 */
export function deleteAccount(request: Request): Promise<Response> {
  return safely(async () => {
    requireSameOrigin(request)
    const body = loginSchema.parse(await readJson(request))
    // Shares the login budget: this endpoint also reveals a valid password.
    await enforceRateLimit('login', 10)

    const files = await deleteUserAccount(await getAuthDeps(), body)
    await removeUploads(files)
    if (readRefreshCookie()) clearAuthCookies()
    return json({ ok: true })
  })
}

export function me(request: Request): Promise<Response> {
  return withUser(request, async ({ user }) => json({ user }))
}
