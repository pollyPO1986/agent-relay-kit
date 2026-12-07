# PERSONAL — `<project>` 專案個人層（只屬於你、不入專案版控）

> **這份檔案是什麼**：這個專案的個人偏好與個人事實。由專案 repo root `CLAUDE.md` 末行
> `@~/.claude/personal/<project>.md` import 載入（同事機器沒這檔＝靜默略過）。
> **怎麼來的**：`bootstrap.sh` 從 `templates/PERSONAL_PROJECT.template.md` 複製到
> `~/.claude/personal/<project>.md`（已存在不覆蓋）；`/setup` 填筆記 profile 與位置。
> **拆分判準**：「希望同事的 AI 也遵守」→ 專案 repo（CLAUDE.md／docs/）；「只屬於自己」→ 本檔。
> **跟全域層的關係**：跨專案偏好與制度路由表住 `~/.claude/personal/_global.md`；本檔只寫
> 專案專屬或要覆寫的部分。**專案層覆寫全域層。**

```text
# 機器可讀設定（/setup 寫、/ko 讀；不要放進 HTML 註解——import 進 context 時註解會被剝掉）
setup:notes_profile=TODO
setup:notes_dir=TODO
setup:notes_vcs=no
```

## 0. 🗺️ 制度路由

- 路由表見 `~/.claude/personal/_global.md` §0（已在 context）。
- **主 repo 絕對路徑**：`<填入，例如 <home>/Works/<project>>`——worktree 的 `.claude/` 沒有 `project-rules/` symlink，在 worktree session 讀專案層規則請用 `<主 repo>/.claude/project-rules/<檔>`（通用制度檔在 `~/.claude/agent-relay-rules/`，不受 worktree 影響）。

## 1. ⚖️ 規則覆寫

- 本專案要改掉 agent-relay-kit `rules/` 或全域層 `_global.md` 的某一條時寫在這裡。**一條覆寫一行，寫明覆寫哪個檔的哪一條**；沒寫條號的不算覆寫（規則見 `rules/MAINTENANCE_AND_LETTER.md` §一-2-2）。
- 格式：`覆寫 <檔> <條號>：<本專案的做法>（理由：<一句>）`
- 例：`覆寫 COLLABORATION_PROTOCOLS.md §1 規則 1：本專案 commit 可直接做，merge 仍先問（理由：個人 side project、只有我一人）`
- （空＝本專案不覆寫任何規則）

## 2. 🤝 互動偏好覆寫

- （空＝全部繼承 `_global.md` §2；要覆寫的條目寫在這裡，並註明「覆寫全域」）

## 3. 🧰 本機工具鏈

- （本專案用的 skills／MCP／CLI 工具；沒有就留空）

## 4. 🗂️ 文件地圖（多人協作專案才填；單人專案留空）

- **用途**：`rules/JUDGMENT_RUBRICS.md` §7 判斷「主動讀哪些文件、讀到算不算數」時查這張表。專案的具體路徑只寫在這裡，制度檔不寫。
- **沒填會怎樣**：AI 發現專案裡有不同作者或角色的文件時，會先停下來請你補這張表。
- **我的角色**：`<例：前端>`
- **決定階段切分的角色**：`<例：PM>`（背景資訊：說明誰的規劃是上游。AI 回答「下一批做什麼」仍只看個人筆記，不必去找這個角色的文件）

| 來源 | 路徑 | 預設讀取 |
| --- | --- | --- |
| 團隊共同規範 | `<例：CLAUDE.md、docs/conventions/>` | 要產出時查對應條目 |
| 自己角色的文件 | `<例：docs/frontend/>` | 開工必讀 |
| 其他角色的文件 | `<例：docs/backend/api/（後端介面文件）>` | 要串接時才讀 |
| 其他角色的文件（不主動讀） | `<例：docs/backend/plans/（後端排程、分批表）>` | 使用者指名才讀 |
| 個人層與個人筆記 | 本檔、§5 的外部筆記 | 開工必讀 |

## 5. 📌 個人專案事實

- **外部筆記**：`<由 /setup 填：絕對路徑>`（進版控：否）。筆記 profile 見檔頂 `setup:notes_profile`。`/ko` 從這裡找 `HANDOFF.md`。
- **ko 例行檢查**：（session 開場固定要做的事，例如 `git fetch origin main` 對時；沒有就留空）

## 6. 🔗 本機佈署架構

| 位置 | 指向 |
| --- | --- |
| `~/.claude/personal/_global.md` | 全域層（真檔或 agent-relay-kit symlink） |
| `~/.claude/personal/<project>.md` | 本檔 |
| `~/.claude/agent-relay-rules` | `agent-relay-kit/rules/` |
| `~/.claude/skills/<名>` | `agent-relay-kit/skills/<名>/` |
| `~/.claude/agent-relay-hooks` | `agent-relay-kit/hooks/` |
| `~/.claude/agents/<名>.md` | `agent-relay-kit/agents/<名>.md` |

重新佈署：在 agent-relay-kit 根目錄跑 `./bootstrap.sh <project> [主 repo 路徑]`（冪等）。
