import type { DbClient } from '../db/client'
import { and, eq, inArray, ne } from 'drizzle-orm'
import { media, plans, users as usersTable } from '../db/schema'
import { seedDefaultPlansForOwner } from '../db/seed'
import { toPublicUser, type PublicUser } from '../domain/users'
import type { RefreshTokenStore, UserRepository } from '../repositories'
import { createId } from '../utils/id'
import { hashPassword, verifyPassword } from './password'
import {
  ACCESS_TTL_SECONDS,
  signAccessToken,
  signRefreshToken,
  verifyRefreshToken,
} from './tokens'

export interface AuthServiceDeps {
  db: DbClient
  users: UserRepository
  refreshStore: RefreshTokenStore
}

export interface TokenPair {
  accessToken: string
  accessTokenExpiresAt: Date
  refreshToken: string
  refreshTokenExpiresAt: Date
  jti: string
}

export class AuthError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
  ) {
    super(message)
    this.name = 'AuthError'
  }
}

// Precomputed so the "unknown e-mail" login branch spends the same time hashing
// as the "wrong password" branch (enumeration defence).
let dummyHashPromise: Promise<string> | undefined
function getDummyHash(): Promise<string> {
  return (dummyHashPromise ??= hashPassword('enumeration-defense-placeholder'))
}

export async function registerUser(
  deps: AuthServiceDeps,
  input: { email: string; password: string },
): Promise<PublicUser> {
  const email = input.email.toLowerCase()
  if (await deps.users.getByEmail(email)) {
    throw new AuthError(409, 'conflict', 'That email is already registered.')
  }

  const passwordHash = await hashPassword(input.password)
  const userId = createId('user')
  const now = new Date()

  // Atomic: create the user and clone the default plans they start with.
  deps.db.transaction((tx) => {
    tx.insert(usersTable)
      .values({
        id: userId,
        email,
        passwordHash,
        role: 'user',
        createdAt: now,
        updatedAt: now,
      })
      .run()
    seedDefaultPlansForOwner(userId, tx)
  })

  return { id: userId, email, role: 'user' }
}

export async function authenticateUser(
  deps: AuthServiceDeps,
  input: { email: string; password: string },
): Promise<PublicUser> {
  const found = await deps.users.getByEmail(input.email.toLowerCase())
  const hashToCheck = found?.passwordHash ?? (await getDummyHash())
  const passwordOk = await verifyPassword(hashToCheck, input.password)

  if (!found || !passwordOk) {
    throw new AuthError(401, 'unauthorized', 'Invalid email or password.')
  }
  return toPublicUser(found)
}

/**
 * Deletes the account after re-checking the password and returns the uploaded
 * files that no other account references, for the caller to remove from disk.
 */
export async function deleteAccount(
  deps: AuthServiceDeps,
  input: { email: string; password: string },
): Promise<string[]> {
  const { id } = await authenticateUser(deps, input)

  return deps.db.transaction((tx) => {
    const owned = tx
      .select({ fileName: media.fileName })
      .from(media)
      .where(eq(media.userId, id))
      .all()
      .map((row) => row.fileName)
    const shared = new Set(
      tx
        .select({ fileName: media.fileName })
        .from(media)
        .where(and(inArray(media.fileName, owned), ne(media.userId, id)))
        .all()
        .map((row) => row.fileName),
    )
    // The migrated plans.owner_id foreign key has no ON DELETE CASCADE, so the
    // plans have to go first.
    tx.delete(plans).where(eq(plans.ownerId, id)).run()
    tx.delete(usersTable).where(eq(usersTable.id, id)).run()
    return owned.filter((fileName) => !shared.has(fileName))
  })
}

export async function issueTokenPair(
  deps: AuthServiceDeps,
  user: PublicUser,
): Promise<TokenPair> {
  const accessToken = await signAccessToken(user)
  const refresh = await signRefreshToken(user.id)
  await deps.refreshStore.issue(refresh.jti, user.id, refresh.expiresAt)
  return {
    accessToken,
    accessTokenExpiresAt: new Date(Date.now() + ACCESS_TTL_SECONDS * 1000),
    refreshToken: refresh.token,
    refreshTokenExpiresAt: refresh.expiresAt,
    jti: refresh.jti,
  }
}

export async function rotateRefreshToken(
  deps: AuthServiceDeps,
  refreshToken: string,
): Promise<{ user: PublicUser; pair: TokenPair }> {
  const parsed = await verifyRefreshToken(refreshToken)
  if (!parsed) throw new AuthError(401, 'unauthorized', 'Invalid session.')

  if (!(await deps.refreshStore.isActive(parsed.jti))) {
    // Reuse of a rotated or revoked token: assume theft and drop every session.
    await deps.refreshStore.revokeAllForUser(parsed.sub)
    throw new AuthError(
      401,
      'unauthorized',
      'Session expired. Please sign in again.',
    )
  }

  const found = await deps.users.getById(parsed.sub)
  if (!found) {
    throw new AuthError(
      401,
      'unauthorized',
      'Session expired. Please sign in again.',
    )
  }

  await deps.refreshStore.revoke(parsed.jti)
  const user = toPublicUser(found)
  return { user, pair: await issueTokenPair(deps, user) }
}

export async function revokeRefreshToken(
  deps: AuthServiceDeps,
  refreshToken: string,
): Promise<void> {
  const parsed = await verifyRefreshToken(refreshToken)
  if (parsed) await deps.refreshStore.revoke(parsed.jti)
}
