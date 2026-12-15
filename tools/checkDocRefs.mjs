#!/usr/bin/env node
// checkDocRefs — 文件引用機械檢查（保鮮 Phase 2 落地）
// 四類檢查（皆純機械、report-only）：
//   1. 路徑存在性：md 內 inline code 的相對路徑 → fs 驗存在
//   2. npm script 名：`npm run <name>` → 對主 repo package.json scripts
//   3. 版本一致性：主 repo CLAUDE.md 的「`pkg` vX.Y.x」條文 → node_modules 實裝
//   4. 章節引用：制度 repo 自己的檔裡「`X.md` §N」→ 該檔真的有這一節（兩種跑法都檢）
//   5. 個人層章節引用（加 --personal 才跑）：個人層母本目錄底下的 .md 裡的「§N」→ 指到的檔真的有這一節；
//      寫了「§N 規則 M」「§N「名稱」」的，還要在那一節裡找得到「規則 M」「名稱」。結果分有效／無效／解析不了／略過四類，
//      無效與解析不了都列出、exit 1（解析不了不算通過；確認沒寫錯的可用 --allow 登記，格式見 PERSONAL_ALLOW）。
// 個人工具、不入專案版控；語意判斷（狀態過期／雙源）仍歸 /audit-workflow。
// 兩種跑法（都可再加 --personal <個人層母本目錄>，要搭配 --workflow）：
//   專案模式：--repo <主repo> [--notes <筆記目錄>] [--workflow <agent-relay-kit>] [--allow <白名單清單檔>]（三類都檢；專案沒有 package.json＝非 Node 專案，第 2、3 類略過並印一行說明）
//   只掃制度 repo：--workflow <agent-relay-kit> [--allow <白名單清單檔>]（不給 --repo；CI 用）
//     沒有專案可對照，所以只檢第 1 類，而且只檢「住在制度 repo 裡」的路徑（見 WORKFLOW_ONLY_PREFIXES）。
//   制度 repo 自己的檔在任一模式都用第二種判準（它寫的 `.claude/…`、`archive/` 是使用者專案的通稱，不是眼前專案的路徑）。
import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs'
import { basename, dirname, join, resolve } from 'node:path'
import { parseArgs } from 'node:util'

const USAGE = [
  '用法：',
  '  專案模式：node checkDocRefs.mjs --repo <主repo> [--notes <筆記目錄>] [--workflow <agent-relay-kit>] [--allow <白名單清單檔>]',
  '  只掃制度 repo：node checkDocRefs.mjs --workflow <agent-relay-kit> [--allow <白名單清單檔>]',
  '  兩種都可再加：--personal <個人層母本目錄>（檢個人層的章節引用；要搭配 --workflow）',
].join('\n')
const { values: args } = parseArgs({
  options: {
    repo: { type: 'string' },
    notes: { type: 'string' },
    workflow: { type: 'string' },
    allow: { type: 'string' },
    personal: { type: 'string' },
    help: { type: 'boolean' },
  },
})
if (args.help || (!args.repo && !args.workflow)) {
  console.log(USAGE)
  process.exit(args.help ? 0 : 1)
}
if (!args.repo && args.notes) {
  console.log('--notes 要搭配 --repo：筆記裡的路徑指向專案，沒有專案無從對照。\n' + USAGE)
  process.exit(1)
}
if (args.personal && !args.workflow) {
  console.log('--personal 要搭配 --workflow：個人層引用的多半是制度 repo 的檔，沒有制度 repo 無從對照。\n' + USAGE)
  process.exit(1)
}
if (args.personal && !existsSync(resolve(args.personal))) {
  console.log(`--personal 指的目錄不存在：${resolve(args.personal)}`)
  process.exit(1)
}

const repoRoot = args.repo ? resolve(args.repo) : null
const workflowRoot = args.workflow ? resolve(args.workflow) : null
const workflowOnly = !repoRoot // 只掃制度 repo 自己
const roots = [repoRoot, args.notes && resolve(args.notes), workflowRoot].filter(Boolean)

// ---- 掃描對象收集 ----------------------------------------------------------
// repo：CLAUDE.md＋docs/**；notes：根目錄 *.md＋topics/（notes-topics profile 的議題目錄；archive 排除）；
// workflow：CLAUDE.md、README（兩語系）、docs/*.md、rules/、templates/、skills/**、agents/、hooks/README.md、
//   projects/（若存在；個人層母本預設已不在本 repo）。
function mdFilesUnder(dir, recursive = true) {
  if (!existsSync(dir)) return []
  const out = []
  for (const name of readdirSync(dir)) {
    if (name === 'archive' || name.startsWith('.')) continue
    const p = join(dir, name)
    const st = statSync(p)
    if (st.isDirectory()) { if (recursive) out.push(...mdFilesUnder(p)) }
    else if (name.endsWith('.md')) out.push(p)
  }
  return out
}
const targets = [
  ...(repoRoot ? [join(repoRoot, 'CLAUDE.md'), ...mdFilesUnder(join(repoRoot, 'docs'))] : []),
  ...(args.notes ? [...mdFilesUnder(resolve(args.notes), false), ...mdFilesUnder(join(resolve(args.notes), 'topics'))] : []),
  ...(workflowRoot
    ? [join(workflowRoot, 'CLAUDE.md'),
       join(workflowRoot, 'README.md'),
       join(workflowRoot, 'README.en.md'),
       ...mdFilesUnder(join(workflowRoot, 'docs'), false),
       ...mdFilesUnder(join(workflowRoot, 'rules')),
       ...mdFilesUnder(join(workflowRoot, 'templates')),
       ...mdFilesUnder(join(workflowRoot, 'skills')),
       ...mdFilesUnder(join(workflowRoot, 'agents')),
       join(workflowRoot, 'hooks', 'README.md'),
       ...mdFilesUnder(join(workflowRoot, 'projects'))]
    : []),
].filter((p) => existsSync(p))

// ---- 共用：逐行迭代，跳過「變更紀錄」段以後（歷史級）與 fenced code block ----
function* liveLines(text) {
  let inFence = false
  let inHistory = false
  const lines = text.split('\n')
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i]
    if (/^```/.test(line.trim())) inFence = !inFence
    if (/^#{2,}\s.*(變更紀錄|Changelog)/i.test(line)) inHistory = true
    if (inFence || inHistory) continue
    yield [i + 1, line]
  }
}

const findings = []
const report = (file, lineNo, rule, hit) => findings.push(`${file}:${lineNo}｜${rule}｜${hit}`)

// ---- 檢查 1：路徑存在性 ----------------------------------------------------
// 只認「已知專案頂層目錄開頭」的 inline code token，避開套件名（@scope/pkg）與 URL。
const PATH_PREFIXES = /^(docs|server|app|shared|scripts|tests|public|rules|projects|skills|tools|decisions|topics|history|archive|front-end|full-stack|\.claude|\.scratch)\//
// 只掃制度 repo 時：只檢住在制度 repo 裡的頂層目錄；其餘前綴（app/、.claude/、scripts/…）指向使用者的專案，沒有專案可對照，不檢。
// hooks/、templates/、agents/、tests/ 只在這個模式檢；專案模式的 PATH_PREFIXES 不含它們（專案文件裡同名開頭的路徑不一定指制度 repo）。
const WORKFLOW_ONLY_PREFIXES = /^(docs|rules|skills|tools|hooks|templates|agents|tests)\//
const looksDynamic = (t) => /[*{}<>$〔【]/.test(t) || /<[^>]+>/.test(t) || /feature-X/.test(t)
// 否定語境：該行在講「已刪／已移除／被取代」的東西，路徑不存在＝正解、非過期
const NEGATIVE_CONTEXT = /取代|已刪|刪除|不搬|移除|退役|作廢|已不存在|已凍結|撤|移到|已移/
// 白名單：人工判別後登記的已知誤中。核心只放跟專案無關的條目；
// 專案專屬的（教學範例的假想檔、跨 repo 引用、歷史引用）放清單檔，用 --allow 帶入（格式見 readAllowFile）。
const ALLOW = new Set([
  '.claude/agents/', // MODEL_DISPATCH §3 講的是 Claude Code 會 watch 的兩個 scope，非宣稱本專案有此目錄
  ...readAllowFile(args.allow),
])
// readAllowFile <路徑>：一行一個 token（照文件裡 inline code 的原樣）；# 開頭整行為註解，token 後「  # 」之後為註解。
function readAllowFile(path) {
  if (!path) return []
  return readFileSync(resolve(path), 'utf8')
    .split('\n')
    .map((l) => l.replace(/\s+#\s.*$/, '').trim())
    .filter((l) => l && !l.startsWith('#'))
}
// 刻意不入版控的目錄：issue 依 docs/agents/issue-tracker.md 放 .scratch/，檔案不存在屬正常
// 專案模式：`rules/` 是指向制度 repo 的指標，不在專案 repo 裡，略過。只掃制度 repo 時 `rules/` 就在本 repo，要檢。
// `.claude/rules` 現在只會是專案自己的規則資料夾（制度檔改佈署到 ~/.claude/agent-relay-rules），專案模式要檢。
// 制度 repo 自己的檔（不論哪個模式）一律用「只掃制度 repo」的判準：它寫的 `.claude/…`、`archive/` 指的是使用者專案的通稱，
// 不是眼前這個專案的實際路徑，拿專案去對會全是誤報。
const SKIP_WORKFLOW = /^(\.scratch\/|\.claude\/|projects\/)/
const SKIP_PROJECT = /^(\.scratch\/|rules\/?|projects\/)/
const inWorkflowRepo = (file) => Boolean(workflowRoot) && (workflowOnly || file.startsWith(workflowRoot + '/'))
const CONVENTION_DIRS = /^(server\/routes|shared\/types|app\/middleware)\/?$/ // Nuxt 慣例目錄，專案尚未建立屬正常
// 以檔名前綴命中：`docs/adr/0004` 這種只寫編號的引用，對應實體是 0004-<slug>.md
function prefixHit(root, clean) {
  const dir = join(root, dirname(clean))
  const base = basename(clean)
  if (!base || !existsSync(dir)) return false
  try {
    return readdirSync(dir).some((f) => f.startsWith(base + '-'))
  } catch {
    return false
  }
}
function checkPaths(file, text) {
  const wf = workflowOnly || inWorkflowRepo(file)
  const PREFIXES = wf ? WORKFLOW_ONLY_PREFIXES : PATH_PREFIXES
  const SKIP_PREFIXES = wf ? SKIP_WORKFLOW : SKIP_PROJECT
  for (const [lineNo, line] of liveLines(text)) {
    if (NEGATIVE_CONTEXT.test(line)) continue
    for (const m of line.matchAll(/`([^`\s]+)`/g)) {
      const token = m[1]
      // bootstrap 佈署在使用者層的入口（~/.claude/agent-relay-rules/、agent-relay-hooks/）→ 對回制度 repo 的 rules/、hooks/ 檢查
      const deployed = /^~\/\.claude\/agent-relay-(rules|hooks)\/(.+)$/.exec(token)
      if (deployed) {
        if (!workflowRoot || looksDynamic(deployed[2])) continue
        const rel = `${deployed[1]}/${deployed[2].replace(/[),.:;]+$/, '')}`
        if (!existsSync(join(workflowRoot, rel))) report(file, lineNo, '路徑不存在', token)
        continue
      }
      if (!PREFIXES.test(token) || looksDynamic(token)) continue
      if (ALLOW.has(token) || CONVENTION_DIRS.test(token) || SKIP_PREFIXES.test(token)) continue
      const clean = token
        .replace(/[),.:;]+$/, '')
        .replace(/:\d+([,-]\d+)*$/, '') // 行號引用（file.ts:45-51、file.ts:335,341-344）
        .replace(/\/$/, '')
      const bases = [...roots, join(repoRoot ?? workflowRoot, 'docs'), dirname(file)] // 基底：各 root＋docs/（docs 相對引用慣例；只掃制度 repo 時用制度 repo 的 docs/）＋檔案所在目錄
      const found = bases.some(
        (r) => existsSync(join(r, clean)) || existsSync(join(r, clean + '.md')) || prefixHit(r, clean)
      )
      if (!found) report(file, lineNo, '路徑不存在', token)
    }
  }
}

// ---- 檢查 4：章節引用（只檢制度 repo 自己的檔）---------------------------------
// 樣式：`X.md` §N（N＝3、3-1、5-1、一-2-2）；有寫檔名才檢，「協定 §3」這種省略檔名的不檢。
// 目標檔只認制度 repo 裡找得到的（rules/、docs/、根目錄、hooks/README.md）；找不到的檔交給檢查 1，這裡略過。
// 標題取開頭的編號：「## 3. 標題」「### 3-1 標題」「### 2-2. 標題」「## 一、標題」；中文數字大節底下的小節，
//   另外登記成「一-2-2」這種複合鍵，對應 MAINTENANCE_AND_LETTER.md 的寫法。
const sectionCache = new Map()
function sectionKeysOf(path) {
  if (sectionCache.has(path)) return sectionCache.get(path)
  const keys = new Set()
  let top = null
  for (const line of readFileSync(path, 'utf8').split('\n')) {
    const h = /^(#{2,})\s+([0-9]+(?:-[0-9]+)*|[一二三四五六七八九十]+)(?=[.、\s])/.exec(line)
    if (!h) continue
    const key = h[2]
    if (/^[一二三四五六七八九十]+$/.test(key)) top = key
    keys.add(key)
    if (top && key !== top && /^[0-9]/.test(key)) keys.add(`${top}-${key}`)
  }
  sectionCache.set(path, keys)
  return keys
}
function findWorkflowDoc(name) {
  if (!workflowRoot) return null
  const candidates = [
    join(workflowRoot, 'rules', name),
    join(workflowRoot, 'docs', name),
    join(workflowRoot, name),
    ...(name === 'README.md' ? [join(workflowRoot, 'hooks', 'README.md')] : []),
  ]
  return candidates.find((p) => existsSync(p)) ?? null
}
function checkSections(file, text) {
  if (!(workflowOnly || inWorkflowRepo(file))) return
  for (const [lineNo, line] of liveLines(text)) {
    for (const m of line.matchAll(/(?:`[^`\s]*\/)?`?([A-Z][A-Z_]+\.md)`?\s*§\s*([0-9]+(?:-[0-9]+)*|[一二三四五六七八九十]+(?:-[0-9]+)*)/g)) {
      const [, name, sec] = m
      // hooks/README.md 寫成 `hooks/README.md` §N 時要對 hooks 的 README，不是根目錄 README
      const path = /hooks\/README\.md/.test(m[0]) ? join(workflowRoot, 'hooks', 'README.md') : findWorkflowDoc(name)
      if (!path) continue
      if (!sectionKeysOf(path).has(sec)) report(file, lineNo, '章節不存在', `${name} §${sec}`)
    }
  }
}

// ---- 檢查 5：個人層章節引用（--personal） ------------------------------------
// 個人層的寫法比制度 repo 雜：`X.md` §N、X.md §N、§N 規則 M、§N「名稱」、§一-2-2、本檔 §N、同一句接著寫的 §N（沿用前面的檔名）。
// 每個「§」先找檔名：同一句（不跨「；」「。」）裡最近的前一個 .md 檔名或全大寫檔名；寫「本檔」或整句沒有檔名＝本檔。
// 檔名對到哪：制度 repo 的 rules/、docs/、templates/、hooks/README.md；個人層母本目錄（同資料夾優先，再找根目錄）。
// CLAUDE.md、README.md 有很多份同名檔（制度 repo、各專案），認不出是哪份，歸「解析不了」。
// 略過：本身就是標題的行（### §1 …）、歷史引用（「原 X §N」「退役前」「移入」這類語境）。
const personalRoot = args.personal ? resolve(args.personal) : null
const personalStats = { total: 0, valid: 0, invalid: 0, unparsed: 0, skipped: 0 }
const personalUnparsed = []
// 個人層白名單：--allow 清單裡含「｜」的 token，格式＝「個人層相對路徑｜引用」，引用照「解析不了」清單第三欄原樣抄
// （例：`proj/PERSONAL.md｜tailwind.md §10`）。登記後不再列為解析不了、改計入「已登記白名單」；不寫行號，檔案增減行不會失效。
const PERSONAL_ALLOW = new Set([...ALLOW].filter((t) => t.includes('｜')))
const personalAllowUsed = new Set()
let personalAllowed = 0
function unparsed(rel, where, reason, ref) {
  const key = `${rel}｜${ref}`
  if (PERSONAL_ALLOW.has(key)) { personalAllowUsed.add(key); personalAllowed++; return }
  personalStats.unparsed++
  personalUnparsed.push(`${where}｜${reason}｜${ref}`)
}
const HISTORY_CONTEXT = /原\s*`?[A-Z_]|退役|移入|留底|原文|公開版/
function sectionBodyOf(path, key) {
  const lines = readFileSync(path, 'utf8').split('\n')
  let top = null
  let level = 0
  const body = []
  for (const line of lines) {
    const h = /^(#{2,})\s+([0-9]+(?:-[0-9]+)*|[一二三四五六七八九十]+)(?=[.、\s])/.exec(line)
    if (h) {
      const k = h[2]
      if (/^[一二三四五六七八九十]+$/.test(k)) top = k
      const keys = [k, ...(top && k !== top && /^[0-9]/.test(k) ? [`${top}-${k}`] : [])]
      if (level && h[1].length <= level) break
      if (!level && keys.includes(key)) { level = h[1].length; continue }
    } else if (level && /^#{2,}\s/.test(line) && line.match(/^#+/)[0].length <= level) {
      break
    }
    if (level) body.push(line)
  }
  return level ? body.join('\n') : null
}
function resolvePersonalDoc(name, file) {
  if (/^(CLAUDE|README)\.md$/.test(name)) return null
  const wf = findWorkflowDoc(name) ?? (existsSync(join(workflowRoot, 'templates', name)) ? join(workflowRoot, 'templates', name) : null)
  if (wf) return wf
  // 從檔案所在資料夾往上找，最多到個人層母本根目錄（例：專案資料夾的子資料夾引用該專案的 PERSONAL.md）
  for (let dir = dirname(file); dir.startsWith(personalRoot); dir = dirname(dir)) {
    if (existsSync(join(dir, name))) return join(dir, name)
    if (dir === personalRoot) break
  }
  return null
}
function checkPersonal(file, text) {
  const rel = file.slice(personalRoot.length + 1)
  for (const [lineNo, line] of liveLines(text)) {
    if (!line.includes('§')) continue
    const heading = /^#{1,6}\s/.test(line)
    for (const m of line.matchAll(/§\s*([0-9]+(?:-[0-9]+)*|[一二三四五六七八九十]+(?:-[0-9]+)*)?/g)) {
      personalStats.total++
      const sec = m[1]
      const before = line.slice(0, m.index)
      const clause = before.split(/[；。]/).pop()
      if (heading || HISTORY_CONTEXT.test(clause)) { personalStats.skipped++; continue }
      const where = `${rel}:${lineNo}`
      if (!sec) { unparsed(rel, where, '§ 後面不是節號', line.slice(m.index, m.index + 12).trim()); continue }
      // 同一句裡最近的前一個檔名：`path/X.md`、X.md、或全大寫的 X（例 MODEL_DISPATCH，補成 .md）
      const names = [...clause.matchAll(/([A-Za-z0-9_.-]+\.md)|\b([A-Z][A-Z0-9]*(?:_[A-Z0-9]+)+)\b/g)]
      const last = names.pop()
      let name = null
      if (last && !/本檔\s*$/.test(clause)) name = last[1] ?? `${last[2]}.md`
      const target = name ? (/hooks\/README\.md\W*$/.test(clause) ? join(workflowRoot, 'hooks', 'README.md') : resolvePersonalDoc(name, file)) : file
      if (!target) { unparsed(rel, where, '找不到檔或有多份同名檔', `${name} §${sec}`); continue }
      const label = name ? `${name} §${sec}` : `本檔 §${sec}`
      if (!sectionKeysOf(target).has(sec)) {
        // 沒寫檔名、本檔也沒有這一節：多半是指別的檔（例：「見 §0」指個人層），認不出是哪份
        if (!name) { unparsed(rel, where, '沒寫檔名，本檔也沒有這一節', `§${sec}`); continue }
        personalStats.invalid++; report(file, lineNo, '個人層：章節不存在', label); continue
      }
      // 節號後面接「規則 M」或「「名稱」」：要在那一節裡找得到
      const after = line.slice(m.index + m[0].length)
      const rule = /^\s*(規則\s*\d+)/.exec(after)
      const quoted = /^\s*「([^」]+)」/.exec(after)
      const body = (rule || quoted) ? (sectionBodyOf(target, sec) ?? '') : ''
      const squash = (s) => s.replace(/\s+/g, '')
      if (rule && !squash(body).includes(squash(rule[1]))) { personalStats.invalid++; report(file, lineNo, '個人層：該節沒有這條規則', `${label} ${rule[1]}`); continue }
      if (quoted && !squash(body).includes(squash(quoted[1]))) { personalStats.invalid++; report(file, lineNo, '個人層：該節找不到引號裡的名稱', `${label}「${quoted[1]}」`); continue }
      personalStats.valid++
    }
  }
}

// ---- 檢查 2：npm script 名（只在專案模式跑：要對主 repo 的 package.json） ----
// 非 Node 專案（沒有 package.json）：第 2、3 類檢查都要 package.json，整個略過並說明，不要丟 stack trace
const hasPkg = Boolean(repoRoot) && existsSync(join(repoRoot, 'package.json'))
if (repoRoot && !hasPkg) console.log(`ℹ️  ${repoRoot} 沒有 package.json：略過 npm script 名與套件版本兩類檢查，只檢路徑`)
const pkgJson = hasPkg ? JSON.parse(readFileSync(join(repoRoot, 'package.json'), 'utf8')) : {}
const scriptNames = new Set(Object.keys(pkgJson.scripts ?? {}))
function checkNpmScripts(file, text) {
  for (const [lineNo, line] of liveLines(text)) {
    for (const m of line.matchAll(/npm run ([\w:.-]+)/g)) {
      if (!scriptNames.has(m[1])) report(file, lineNo, 'npm script 不存在', `npm run ${m[1]}`)
    }
  }
}

// ---- 檢查 3：版本一致性（只掃主 repo CLAUDE.md） ---------------------------
// 樣式：`pkg` vX.Y.x／`pkg` vX.x；顯示名 → npm 套件名對照表。
const NAME_MAP = new Map(Object.entries({
  Nuxt: 'nuxt', Vue: 'vue', Zod: 'zod', 'Vue Router': 'vue-router',
  Tailwind: 'tailwindcss', 'Dart Sass': 'sass', nitropack: 'nitropack', Vitest: 'vitest',
}))
function installedVersion(pkg) {
  const p = join(repoRoot, 'node_modules', pkg, 'package.json')
  return existsSync(p) ? JSON.parse(readFileSync(p, 'utf8')).version : null
}
function checkVersions() {
  const file = join(repoRoot, 'CLAUDE.md')
  const text = readFileSync(file, 'utf8')
  for (const [lineNo, line] of liveLines(text)) {
    // `@scope/pkg` v1.2.x 或 顯示名 v1.2.x／v1.x
    for (const m of line.matchAll(/(?:`([@\w/-]+)`|(\b[A-Z][\w ]*?))\s+v(\d+)(?:\.(\d+))?\.x/g)) {
      const raw = m[1] ?? m[2]?.trim()
      if (!raw) continue
      const pkg = m[1] ?? NAME_MAP.get(raw)
      if (!pkg) continue
      const actual = installedVersion(pkg)
      if (!actual) continue // 未安裝（如顯示名誤中）→ 不判
      const [maj, min] = actual.split('.')
      const wantMaj = m[3], wantMin = m[4]
      if (maj !== wantMaj || (wantMin !== undefined && min !== wantMin)) {
        report(file, lineNo, '版本條文≠實裝', `${pkg} 條文 v${wantMaj}${wantMin !== undefined ? '.' + wantMin : ''}.x／實裝 ${actual}`)
      }
    }
  }
}

// ---- 執行 ------------------------------------------------------------------
for (const file of targets) {
  const text = readFileSync(file, 'utf8')
  checkPaths(file, text)
  checkSections(file, text)
  if (hasPkg) checkNpmScripts(file, text)
}
if (hasPkg && existsSync(join(repoRoot, 'CLAUDE.md'))) checkVersions()
const personalFiles = personalRoot ? mdFilesUnder(personalRoot) : []
for (const file of personalFiles) checkPersonal(file, readFileSync(file, 'utf8'))

const mode = workflowOnly ? '；只掃制度 repo：檢路徑與章節引用' : ''
if (personalRoot) {
  const s = personalStats
  console.log(`個人層章節引用（${personalFiles.length} 檔）：共 ${s.total} 處——有效 ${s.valid}、無效 ${s.invalid}、解析不了 ${s.unparsed}、略過 ${s.skipped}（標題列與歷史引用）${PERSONAL_ALLOW.size ? `、已登記白名單 ${personalAllowed}` : ''}`)
  if (personalUnparsed.length) console.log(['解析不了（不算通過，請人工判斷或改寫成「`X.md` §N」）：', ...personalUnparsed].join('\n'))
  const stale = [...PERSONAL_ALLOW].filter((t) => !personalAllowUsed.has(t))
  if (stale.length) console.log(['⚠️ 白名單裡這些個人層條目已對不到任何引用，請從清單檔刪掉（不影響通過與否）：', ...stale].join('\n'))
}
if (findings.length || personalUnparsed.length) {
  if (findings.length) console.log(findings.join('\n'))
  const extra = personalUnparsed.length ? `；個人層解析不了 ${personalUnparsed.length} 處` : ''
  console.log(`\ncheck:doc-refs — ${findings.length} 筆待確認${extra}（report-only；歷史引用誤中請人工判別${mode}）`)
  process.exit(1)
}
console.log(`check:doc-refs — 全部通過（掃描 ${targets.length} 檔${personalRoot ? `＋個人層 ${personalFiles.length} 檔` : ''}${mode}）`)
