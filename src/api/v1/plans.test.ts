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

import {
  createPlan,
  deletePlan,
  getPlan,
  listPlans,
  reorderPlans,
  updatePlan,
} from './plans'

const newPlan = {
  name: 'Push day',
  description: 'Chest and triceps',
  daysPerWeek: 3,
  activities: [{ name: 'Bench press', type: 'exercise', duration: 60 }],
}

describe('/api/v1/plans', () => {
  let owner: string
  let other: string

  beforeEach(async () => {
    db = createDb(':memory:')
    runMigrations(db)
    resetRateLimits()
    owner = await registerOwner('owner@example.com')
    other = await registerOwner('other@example.com')
  })

  it('rejects unauthenticated requests', async () => {
    const res = await listPlans(call('/api/v1/plans', 'GET', null))
    expect(res.status).toBe(401)
    expect((await res.json()).error.code).toBe('unauthorized')
  })

  it('lists the default plans cloned at registration', async () => {
    const res = await listPlans(call('/api/v1/plans', 'GET', owner))
    const body = await res.json()
    expect(res.status).toBe(200)
    expect(body.plans).toHaveLength(3)
  })

  it('creates, reads, patches and deletes a plan', async () => {
    const created = await createPlan(
      call('/api/v1/plans', 'POST', owner, newPlan),
    )
    expect(created.status).toBe(201)
    const { plan } = await created.json()
    expect(plan.name).toBe('Push day')
    expect(plan.activities).toHaveLength(1)

    const got = await getPlan(
      call(`/api/v1/plans/${plan.id}`, 'GET', owner),
      plan.id,
    )
    expect(got.status).toBe(200)
    expect((await got.json()).plan.id).toBe(plan.id)

    const patched = await updatePlan(
      call(`/api/v1/plans/${plan.id}`, 'PATCH', owner, { name: 'Pull day' }),
      plan.id,
    )
    expect(patched.status).toBe(200)
    expect((await patched.json()).plan.name).toBe('Pull day')

    const removed = await deletePlan(
      call(`/api/v1/plans/${plan.id}`, 'DELETE', owner),
      plan.id,
    )
    expect(removed.status).toBe(200)
    expect(await removed.json()).toEqual({ id: plan.id })

    const gone = await getPlan(
      call(`/api/v1/plans/${plan.id}`, 'GET', owner),
      plan.id,
    )
    expect(gone.status).toBe(404)
  })

  it('defaults activity duration to 120 s when a PATCH omits it', async () => {
    const { plan } = await (
      await createPlan(call('/api/v1/plans', 'POST', owner, newPlan))
    ).json()
    const res = await updatePlan(
      call(`/api/v1/plans/${plan.id}`, 'PATCH', owner, {
        activities: [{ name: 'Rest', type: 'rest' }],
      }),
      plan.id,
    )
    expect(res.status).toBe(200)
    const body = await res.json()
    expect(body.plan.activities[0].duration).toBe(120)
  })

  it('reorders plans', async () => {
    const list = await (
      await listPlans(call('/api/v1/plans', 'GET', owner))
    ).json()
    const reversed = list.plans.map((p: { id: string }) => p.id).reverse()

    const res = await reorderPlans(
      call('/api/v1/plans/reorder', 'POST', owner, { orderedIds: reversed }),
    )
    expect(res.status).toBe(200)
    expect(await res.json()).toEqual({ ok: true })

    const after = await (
      await listPlans(call('/api/v1/plans', 'GET', owner))
    ).json()
    expect(after.plans.map((p: { id: string }) => p.id)).toEqual(reversed)
  })

  it('returns 404 for another user plan on GET, PATCH and DELETE', async () => {
    const { plan } = await (
      await createPlan(call('/api/v1/plans', 'POST', owner, newPlan))
    ).json()
    const path = `/api/v1/plans/${plan.id}`

    expect((await getPlan(call(path, 'GET', other), plan.id)).status).toBe(404)
    expect(
      (await updatePlan(call(path, 'PATCH', other, { name: 'x' }), plan.id))
        .status,
    ).toBe(404)
    expect(
      (await deletePlan(call(path, 'DELETE', other), plan.id)).status,
    ).toBe(404)

    const still = await getPlan(call(path, 'GET', owner), plan.id)
    expect(still.status).toBe(200)
  })

  it('returns 400 with issues for an invalid body', async () => {
    const res = await createPlan(
      call('/api/v1/plans', 'POST', owner, { name: '', daysPerWeek: 9 }),
    )
    const body = await res.json()
    expect(res.status).toBe(400)
    expect(body.error.code).toBe('validation')
    expect(body.error.issues.length).toBeGreaterThan(0)

    const bad = await reorderPlans(
      call('/api/v1/plans/reorder', 'POST', owner, { orderedIds: 'nope' }),
    )
    expect(bad.status).toBe(400)
  })
})
