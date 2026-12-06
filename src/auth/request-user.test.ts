import { beforeEach, describe, expect, it, vi } from 'vitest'
import type { PublicUser } from '../domain/users'
import { getRequestUser, isInvalidBearer } from './request-user'
import { ACCESS_TTL_SECONDS, signAccessToken } from './tokens'
import { SignJWT } from 'jose'

process.env.JWT_SECRET = 'test-secret-at-least-16-chars-long'

const bearerUser: PublicUser = {
  id: 'user-b',
  email: 'b@example.com',
  role: 'user',
}
const cookieUser: PublicUser = {
  id: 'user-c',
  email: 'c@example.com',
  role: 'user',
}

let sessionUser: PublicUser | null = null
vi.mock('./session', () => ({
  getSessionUser: vi.fn(() => Promise.resolve(sessionUser)),
}))

function req(authorization?: string): Request {
  return new Request('http://localhost/api/v1/me', {
    headers: authorization ? { authorization } : {},
  })
}

describe('getRequestUser', () => {
  beforeEach(() => {
    sessionUser = cookieUser
  })

  it('resolves a valid bearer as via "bearer"', async () => {
    const token = await signAccessToken(bearerUser)
    expect(await getRequestUser(req(`Bearer ${token}`))).toEqual({
      user: bearerUser,
      via: 'bearer',
    })
  })

  it('returns null for a nonsense bearer without falling back to the cookie', async () => {
    expect(await getRequestUser(req('Bearer nonsense'))).toBeNull()
  })

  it('returns null for an expired bearer without falling back to the cookie', async () => {
    const expired = await new SignJWT({
      role: bearerUser.role,
      email: bearerUser.email,
    })
      .setProtectedHeader({ alg: 'HS256' })
      .setSubject(bearerUser.id)
      .setIssuedAt(Math.floor(Date.now() / 1000) - ACCESS_TTL_SECONDS * 2)
      .setExpirationTime(Math.floor(Date.now() / 1000) - ACCESS_TTL_SECONDS)
      .sign(new TextEncoder().encode(process.env.JWT_SECRET))

    expect(await getRequestUser(req(`Bearer ${expired}`))).toBeNull()
  })

  it('does not treat a tap_ MCP token as a bearer', async () => {
    const request = req('Bearer tap_abc123')

    expect(isInvalidBearer(request)).toBe(false)
    expect(await getRequestUser(request)).toEqual({
      user: cookieUser,
      via: 'cookie',
    })
    sessionUser = null
    expect(await getRequestUser(request)).toBeNull()
  })

  it('uses the cookie session without an Authorization header', async () => {
    expect(await getRequestUser(req())).toEqual({
      user: cookieUser,
      via: 'cookie',
    })
    sessionUser = null
    expect(await getRequestUser(req())).toBeNull()
  })
})

describe('isInvalidBearer', () => {
  it('is true only for a JWT-style bearer header', () => {
    expect(isInvalidBearer(req('Bearer abc.def.ghi'))).toBe(true)
    expect(isInvalidBearer(req('Basic abc'))).toBe(false)
    expect(isInvalidBearer(req())).toBe(false)
  })
})
