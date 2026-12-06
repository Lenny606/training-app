import { DEFAULT_MODEL, MODELS } from '../../ai/models'
import { json, withUser } from './http'

export function listChatModels(request: Request): Promise<Response> {
  return withUser(request, async () =>
    json({ models: MODELS, defaultModel: DEFAULT_MODEL }),
  )
}
