import { ZodError } from 'zod'
import { AuthError } from '../../auth/auth-service'
import {
  getRequestUser,
  isInvalidBearer,
  type RequestUser,
} from '../../auth/request-user'
import { PlanNotFoundError } from '../../repositories/plan-repository'
import { VideoValidationError } from '../../repositories/video-repository'

export type ApiErrorCode =
  | 'validation'
  | 'unauthorized'
  | 'forbidden'
  | 'not_found'
  | 'conflict'
  | 'rate_limited'
  | 'internal'

export class ApiError extends Error {
  constructor(
    readonly status: number,
    readonly code: ApiErrorCode,
    message: string,
    readonly issues?: unknown[],
  ) {
    super(message)
    this.name = 'ApiError'
  }
}

export function json(data: unknown, status = 200, headers?: HeadersInit) {
  return Response.json(data, { status, headers })
}

export function apiError(
  status: number,
  code: ApiErrorCode,
  message: string,
  issues?: unknown[],
  headers?: HeadersInit,
): Response {
  const error = issues ? { code, message, issues } : { code, message }
  return Response.json({ error }, { status, headers })
}

export async function readJson(request: Request): Promise<unknown> {
  try {
    return await request.json()
  } catch {
    throw new ApiError(400, 'validation', 'Request body must be valid JSON.')
  }
}

/** Maps anything thrown by a handler to the `/api/v1` error envelope. */
export function mapError(error: unknown): Response {
  if (error instanceof ApiError) {
    return apiError(error.status, error.code, error.message, error.issues)
  }
  if (error instanceof AuthError) {
    return apiError(error.status, error.code as ApiErrorCode, error.message)
  }
  if (error instanceof ZodError) {
    return apiError(
      400,
      'validation',
      error.issues[0]?.message ?? 'Invalid request.',
      error.issues,
    )
  }
  if (error instanceof VideoValidationError) {
    return apiError(400, 'validation', error.message)
  }
  if (error instanceof PlanNotFoundError) {
    return apiError(404, 'not_found', error.message)
  }
  // Log the name only: messages from lower layers may embed credentials.
  console.error(
    '[api/v1] unhandled error:',
    error instanceof Error ? error.name : typeof error,
  )
  return apiError(500, 'internal', 'Internal server error.')
}

export async function safely(run: () => Promise<Response>): Promise<Response> {
  try {
    return await run()
  } catch (error) {
    return mapError(error)
  }
}

/** Lightweight CSRF defence for cookie-authenticated non-GET requests. */
export function isSameOrigin(request: Request): boolean {
  const origin = request.headers.get('origin')
  if (!origin) return true // non-browser client or same-origin without Origin
  const host = request.headers.get('host') ?? new URL(request.url).host
  try {
    return new URL(origin).host === host
  } catch {
    return false
  }
}

export function requireSameOrigin(request: Request): void {
  if (!isSameOrigin(request)) {
    throw new ApiError(403, 'forbidden', 'Cross-origin request rejected.')
  }
}

const SAFE_METHODS = new Set(['GET', 'HEAD', 'OPTIONS'])

export function withUser(
  request: Request,
  handler: (ctx: RequestUser) => Promise<Response>,
): Promise<Response> {
  return safely(async () => {
    const auth = await getRequestUser(request)
    if (!auth) {
      return apiError(
        401,
        'unauthorized',
        'Authentication required.',
        undefined,
        isInvalidBearer(request)
          ? { 'WWW-Authenticate': 'Bearer error="invalid_token"' }
          : undefined,
      )
    }
    if (auth.via === 'cookie' && !SAFE_METHODS.has(request.method)) {
      requireSameOrigin(request)
    }
    return handler(auth)
  })
}
