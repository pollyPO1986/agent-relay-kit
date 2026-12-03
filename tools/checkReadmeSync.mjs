#!/usr/bin/env node
// checkReadmeSync — 兩語系 README 結構比對（零依賴、只讀不改檔）
// 用途：README.md（權威）與 README.en.md（翻譯）改了一份忘了改另一份時亮紅燈。
// 只比「翻譯不該改變的骨架」，不比文字內容：
//   1. 標題：依出現順序比各標題的層級（# 的數量）
//   2. 程式碼區塊：依出現順序比數量、語言標記、行數
//      （內容不逐字比：結構樹的說明欄會翻譯）
//   3. 相對連結與圖片路徑：集合要相同（http(s)、mailto、純錨點、兩份 README 互連不算）
// 不比行內程式碼：佔位字（<專案名>／<project-name>）與英文版引用的中文輸出都屬正常差異。
// 用法：node tools/checkReadmeSync.mjs [repo 根目錄，預設 .]
// 結果：一致印一行通過、exit 0；有差異逐條列出、exit 1。
import { existsSync, readFileSync } from 'node:fs'
import { join } from 'node:path'

const root = process.argv[2] ?? '.'
const FILES = ['README.md', 'README.en.md']

for (const f of FILES) {
  if (!existsSync(join(root, f))) {
    console.error(`check:readme-sync — 找不到 ${join(root, f)}`)
    process.exit(2)
  }
}

function parse(file) {
  const lines = readFileSync(join(root, file), 'utf8').split('\n')
  const headings = []
  const blocks = []
  const links = new Set()
  let block = null
  lines.forEach((line, i) => {
    const fence = line.match(/^(```+|~~~+)\s*(\S*)/)
    if (fence) {
      if (block) {
        blocks.push(block)
        block = null
      } else {
        block = { lang: fence[2] || '（無）', lines: 0, at: i + 1 }
      }
      return
    }
    if (block) {
      block.lines++
      return
    }
    const h = line.match(/^(#{1,6})\s+(.*)$/)
    if (h) headings.push({ level: h[1].length, text: h[2].trim(), at: i + 1 })
    for (const m of line.matchAll(/\]\(([^)\s]+)/g)) {
      const target = m[1].split('#')[0]
      if (!target) continue
      if (/^(https?:|mailto:)/.test(target)) continue
      if (FILES.includes(target)) continue
      links.add(target)
    }
  })
  if (block) blocks.push({ ...block, unclosed: true })
  return { headings, blocks, links }
}

const [a, b] = FILES.map(parse)
const [na, nb] = FILES
const problems = []

// 1. 標題
const hMax = Math.max(a.headings.length, b.headings.length)
for (let i = 0; i < hMax; i++) {
  const x = a.headings[i]
  const y = b.headings[i]
  if (!x || !y || x.level !== y.level) {
    const show = (h, n) => (h ? `${n}:${h.at} ${'#'.repeat(h.level)} ${h.text}` : `${n}：沒有第 ${i + 1} 個標題`)
    problems.push(`標題第 ${i + 1} 個對不上：${show(x, na)} ／ ${show(y, nb)}`)
    break // 第一個錯位之後全部會連鎖錯位，只報第一個
  }
}
if (a.headings.length !== b.headings.length) {
  problems.push(`標題總數不同：${na} ${a.headings.length} 個 ／ ${nb} ${b.headings.length} 個`)
}

// 2. 程式碼區塊
for (const [p, n] of [[a, na], [b, nb]]) {
  for (const blk of p.blocks) if (blk.unclosed) problems.push(`${n}:${blk.at} 程式碼區塊沒有結尾的 \`\`\``)
}
if (a.blocks.length !== b.blocks.length) {
  problems.push(`程式碼區塊數量不同：${na} ${a.blocks.length} 個 ／ ${nb} ${b.blocks.length} 個`)
} else {
  a.blocks.forEach((x, i) => {
    const y = b.blocks[i]
    if (x.lang !== y.lang || x.lines !== y.lines) {
      problems.push(
        `程式碼區塊第 ${i + 1} 個不同：${na}:${x.at}（${x.lang}，${x.lines} 行）／ ${nb}:${y.at}（${y.lang}，${y.lines} 行）`,
      )
    }
  })
}

// 3. 相對連結與圖片
for (const [p, q, n, m] of [[a, b, na, nb], [b, a, nb, na]]) {
  for (const t of p.links) if (!q.links.has(t)) problems.push(`連結 ${t}：${n} 有、${m} 沒有`)
}

if (problems.length) {
  console.error(`check:readme-sync — ${problems.length} 處不同步（${na} 是權威，請把 ${nb} 改成同樣的結構）：`)
  for (const p of problems) console.error(`  - ${p}`)
  process.exit(1)
}
console.log(
  `check:readme-sync — 全部通過（標題 ${a.headings.length} 個、程式碼區塊 ${a.blocks.length} 個、相對連結 ${a.links.size} 個）`,
)
