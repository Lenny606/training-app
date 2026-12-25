import type { PublicUser } from '../domain/users'
import { getSessionUser } from './session'
import { verifyAccessToken } from './tokens'

export type RequestUser = { user: PublicUser; via: 'bearer' | 'cookie' }

// MCP personal API tokens use this prefix and are not valid on /api/v1.
const API_TOKEN_PREFIX = 'tap_'

function readBearer(request: Request): string | null {
  const header = request.headers.get('authorization') ?? ''
  const token = header.match(/^Bearer\s+(\S+)$/i)?.[1]
  if (!token || token.startsWith(API_TOKEN_PREFIX)) return null
  return token
}

/**
 * Resolves the caller from `Authorization: Bearer <access JWT>` or, without that
 * header, from the session cookies. A bearer that fails verification never falls
 * back to the cookie, so a client with a stale token learns it must refresh.
 */
export async function getRequestUser(
  request: Request,
): Promise<RequestUser | null> {
  const bearer = readBearer(request)
  if (bearer) {
    const user = await verifyAccessToken(bearer)
    return user ? { user, via: 'bearer' } : null
  }
  const user = await getSessionUser()
  return user ? { user, via: 'cookie' } : null
}

/** True when the request carries a JWT bearer, so a 401 should say `invalid_token`. */
export function isInvalidBearer(request: Request): boolean {
  return readBearer(request) !== null
}
