import type { NextConfig } from 'next'

// Reiner Statik-Export: läuft auf jedem Webspace, es gibt keinen Server mit geheimen Schlüsseln.
const config: NextConfig = {
  output: 'export',
  images: { unoptimized: true },
  turbopack: { root: __dirname },
}
export default config
