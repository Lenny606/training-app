// Lists reports of AI images and, given a directory, exports the images there:
//   npm run reports [-- <dir>]
// Uses only runtime deps, so it also works on the VPS.
import { mkdirSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import Database from 'better-sqlite3'

const outDir = process.argv[2]
const db = new Database(process.env.DATABASE_URL ?? './data/app.db', {
  readonly: true,
  fileMustExist: true,
})
const rows = db
  .prepare('SELECT * FROM content_reports ORDER BY created_at DESC')
  .all()
db.close()

if (outDir) mkdirSync(outDir, { recursive: true })
for (const row of rows) {
  const at = new Date(row.created_at * 1000).toISOString()
  console.log(`${at}  ${row.id}  ${row.reason}  ${row.user_id}`)
  console.log(`  ${row.original_name}`)
  if (row.details) console.log(`  ${row.details}`)
  if (outDir && row.image) {
    const file = join(outDir, `${row.id}.${row.mime_type.split('/')[1]}`)
    writeFileSync(file, row.image)
    console.log(`  ${file}`)
  }
}
console.log(`${rows.length} report(s)`)
