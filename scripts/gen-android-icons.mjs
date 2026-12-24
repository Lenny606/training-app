// Renders the Android launcher icons and the Google Play icon from
// public/favicon.svg. Run with: node scripts/gen-android-icons.mjs
import { mkdirSync, readFileSync } from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import sharp from 'sharp'

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')
const res = path.join(root, 'flutter/android/app/src/main/res')
const svg = readFileSync(path.join(root, 'public/favicon.svg'), 'utf8')

const defs = svg.match(/<defs>[\s\S]*<\/defs>/)?.[0]
const mark = svg.match(/<g filter[\s\S]*<\/g>/)?.[0]
if (!defs || !mark)
  throw new Error('favicon.svg no longer has the expected parts')

const wrap = (viewBox, body) =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${viewBox}" width="1024" height="1024">${defs}${body}</svg>`

// Launchers crop adaptive icons to the central 66 of 108 dp, so the mark is
// scaled down to fit that circle.
const foreground = wrap('-41 -14 594 594', mark)
// Google Play applies its own corner mask, so the store icon is a full square.
const store = wrap(
  '0 0 512 512',
  `<rect width="512" height="512" fill="url(#bgGrad)"/>${mark}`,
)

async function render(source, size, file) {
  mkdirSync(path.dirname(file), { recursive: true })
  await sharp(Buffer.from(source)).resize(size, size).png().toFile(file)
}

const densities = { mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 }
for (const [name, scale] of Object.entries(densities)) {
  const dir = path.join(res, `mipmap-${name}`)
  await render(svg, 48 * scale, path.join(dir, 'ic_launcher.png'))
  await render(
    foreground,
    108 * scale,
    path.join(dir, 'ic_launcher_foreground.png'),
  )
}
await render(store, 512, path.join(root, 'flutter/store/icon-512.png'))
