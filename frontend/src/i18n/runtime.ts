import { coreEn, coreEs, coreZh } from './domains/core.gen'
import { vmEn, vmEs, vmZh } from './domains/vm.gen'

export const builtinDict: Record<'zh-CN' | 'en-US' | 'es-ES', Record<string, string>> = {
  'zh-CN': { ...coreZh, ...vmZh },
  'en-US': { ...coreEn, ...vmEn },
  'es-ES': { ...coreEs, ...vmEs },
}

export function registerBuiltinDomain(
  zh: Record<string, string>,
  en: Record<string, string>,
  es: Record<string, string>,
): void {
  Object.assign(builtinDict['zh-CN'], zh)
  Object.assign(builtinDict['en-US'], en)
  Object.assign(builtinDict['es-ES'], es)
}
