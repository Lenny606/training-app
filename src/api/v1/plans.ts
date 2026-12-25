import { z } from 'zod'
import { newPlanInput } from '../../db/validation'
import { ApiError, json, readJson, withUser } from './http'

async function getRepo() {
  const { SqlitePlanRepository } =
    await import('../../repositories/sqlite-plan-repository')
  const { runMigrations } = await import('../../db/migrate')

  runMigrations()
  return new SqlitePlanRepository()
}

const planPatchBody = newPlanInput.partial()
const reorderBody = z.object({ orderedIds: z.array(z.string().min(1)) })

const notFound = (planId: string) =>
  new ApiError(404, 'not_found', `Plan not found: ${planId}`)

export function listPlans(request: Request): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const repo = await getRepo()
    return json({ plans: await repo.list(user.id) })
  })
}

export function createPlan(request: Request): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const body = newPlanInput.parse(await readJson(request))
    const repo = await getRepo()
    return json({ plan: await repo.create(body, user.id) }, 201)
  })
}

export function getPlan(request: Request, planId: string): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const repo = await getRepo()
    const plan = await repo.getById(planId, user.id)
    if (!plan) throw notFound(planId)
    return json({ plan })
  })
}

export function updatePlan(
  request: Request,
  planId: string,
): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const patch = planPatchBody.parse(await readJson(request))
    const repo = await getRepo()
    return json({ plan: await repo.update(planId, patch, user.id) })
  })
}

export function deletePlan(
  request: Request,
  planId: string,
): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const repo = await getRepo()
    // `remove` silently ignores unknown ids, so ownership is checked here.
    if (!(await repo.getById(planId, user.id))) throw notFound(planId)
    await repo.remove(planId, user.id)
    return json({ id: planId })
  })
}

export function reorderPlans(request: Request): Promise<Response> {
  return withUser(request, async ({ user }) => {
    const body = reorderBody.parse(await readJson(request))
    const repo = await getRepo()
    await repo.reorder(body.orderedIds, user.id)
    return json({ ok: true })
  })
}
