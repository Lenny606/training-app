import { register } from './auth'

export const PASSWORD = 'correct-horse-battery'

export function call(
  path: string,
  method: string,
  token: string | null,
  body?: unknown,
): Request {
  return new Request(`http://localhost${path}`, {
    method,
    headers: {
      ...(body === undefined ? {} : { 'content-type': 'application/json' }),
      ...(token ? { authorization: `Bearer ${token}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  })
}

export async function registerOwner(email: string): Promise<string> {
  const res = await register(
    call('/api/v1/auth/register', 'POST', null, {
      email,
      password: PASSWORD,
      transport: 'token',
    }),
  )
  const body = await res.json()
  return body.accessToken as string
}
