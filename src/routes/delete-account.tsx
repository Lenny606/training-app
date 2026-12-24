import { useState } from 'react'
import { Link, createFileRoute, useRouter } from '@tanstack/react-router'
import { AuthForm } from '../components/auth/AuthForm'

// Public on purpose: Google Play requires a deletion page that works without
// the app and without an active session.
export const Route = createFileRoute('/delete-account')({
  component: DeleteAccountPage,
})

async function requestDeletion(email: string, password: string) {
  const res = await fetch('/api/v1/auth/delete-account', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ email, password }),
  })
  if (res.ok) return
  const body = await res.json().catch(() => null)
  throw new Error(
    body?.error?.message ?? 'Something went wrong. Please try again.',
  )
}

function DeleteAccountPage() {
  const router = useRouter()
  const [deleted, setDeleted] = useState(false)

  async function handleSubmit(email: string, password: string) {
    if (!window.confirm('Permanently delete this account and all its data?')) {
      throw new Error('Nothing was deleted.')
    }
    await requestDeletion(email, password)
    setDeleted(true)
    await router.invalidate()
  }

  if (deleted) {
    return (
      <main className="page-wrap py-10 sm:py-16 max-w-sm mx-auto">
        <div role="status" className="demo-panel p-6 sm:p-8">
          <h1 className="m-0 mb-2 font-display text-2xl font-extrabold text-ink">
            Account deleted
          </h1>
          <p className="m-0 text-sm text-ink-soft">
            Your Apex account and its data have been removed.
          </p>
        </div>
      </main>
    )
  }

  return (
    <AuthForm
      title="Delete account"
      submitLabel="Delete my account"
      onSubmit={handleSubmit}
      intro={
        <div className="flex flex-col gap-2 text-sm text-ink-soft">
          <p className="m-0">
            Sign in below to permanently delete your Apex account. This removes
            your email and password, training plans, workout history, uploaded
            photos and videos, saved YouTube links, assistant conversations and
            API tokens. It takes effect immediately and cannot be undone.
          </p>
          <p className="m-0">
            See the{' '}
            <Link to="/privacy" className="font-semibold text-lagoon">
              privacy policy
            </Link>{' '}
            for details.
          </p>
        </div>
      }
      footer={{ prompt: 'Changed your mind?', linkLabel: 'Go back', to: '/' }}
    />
  )
}
