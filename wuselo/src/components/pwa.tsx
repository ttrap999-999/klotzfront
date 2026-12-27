'use client'
import { useEffect, useSyncExternalStore } from 'react'

type InstallEvent = Event & { prompt: () => Promise<void>; userChoice: Promise<{ outcome: string }> }
let angebot: InstallEvent | null = null
const hoerer = new Set<() => void>()
if (typeof window !== 'undefined') {
  window.addEventListener('beforeinstallprompt', (e) => { e.preventDefault(); angebot = e as InstallEvent; hoerer.forEach((f) => f()) })
  window.addEventListener('appinstalled', () => { angebot = null; hoerer.forEach((f) => f()) })
}
export const useInstall = () => useSyncExternalStore((f) => { hoerer.add(f); return () => hoerer.delete(f) }, () => angebot, () => null)
export async function installiere() { if (!angebot) return; await angebot.prompt(); await angebot.userChoice; angebot = null; hoerer.forEach((f) => f()) }

export function ServiceWorker() {
  useEffect(() => { if (process.env.NODE_ENV === 'production' && 'serviceWorker' in navigator) navigator.serviceWorker.register('/sw.js').catch(() => {}) }, [])
  return null
}
