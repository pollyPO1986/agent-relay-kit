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

### 1-1. 🔀 Git 流程

- **用途**：這個專案從 commit 到合併怎麼走，固定寫在下面 5 個小標底下。AI 換窗後到這裡找，不用從各處拼湊。
- **跟 §1 的分工**：這節寫流程步驟；改掉預設的那一條仍要在 §1 寫一行「覆寫 <檔> <條號>」才算數。只在這節寫步驟、§1 沒有對應覆寫行＝不算覆寫，照預設做。
- **沒改的小標寫「照預設」**，括號裡的預設出處保留，方便查。
- **跟 `autoMode` 的關係**：這節是權威全文。如果使用者層 `~/.claude/settings.json` 的 `autoMode.environment` 也寫了這個專案的交付流程（讓自動模式的分類器放行），那份是鏡像：開頭標明「鏡像，權威＝`~/.claude/personal/<project>.md` §1-1」，改這節時同步改它（同步規則見 `rules/MAINTENANCE_AND_LETTER.md` §一-4）。要鏡像的原因：分類器只從使用者層、組織管理設定與 `--settings` 讀 `autoMode`，值是純文字、不能引用其他檔案（官方文件 auto-mode-config）。

1. **何時 commit**：照預設（`rules/COLLABORATION_PROTOCOLS.md` §1 規則 1：改完停在 staging 之前，使用者說「review OK」或「幫我 commit」才動手）
2. **誰 push、誰開 PR**：照預設（全域層 `_global.md` §2「Git 操作權限」）
3. **合併條件**：照預設（`rules/COLLABORATION_PROTOCOLS.md` §1「合併同理」：合併一律等使用者明確下指令）
4. **合併後對齊**：照預設（制度沒有固定步驟，合併的人自己對齊）
5. **署名**：照預設（使用者層 `~/.claude/settings.json` 的 `attribution`）。這個專案要用不同署名時，寫明署名內容與覆寫它的設定檔（例：專案的 `.claude/settings.local.json`）

- 例（只有自己維護、CI 只擋得到 PR 的 repo）：
  1. 何時 commit：照預設
  2. 誰 push、誰開 PR：使用者說「review OK」後由 AI 做，`git push -u origin HEAD` → `gh pr create --base <主分支>`
  3. 合併條件：`gh pr checks --watch` 全綠才 `gh pr merge --squash --delete-branch`；任何一項紅燈就停下回報，不自行修到綠再合併
  4. 合併後對齊：`git checkout <主分支>` → `git pull --ff-only` → 回報 PR 編號與合併後的 SHA
  5. 署名：照預設
  - 這個例子在 §1 要有對應的覆寫行：`COLLABORATION_PROTOCOLS.md` §1「合併同理」（review OK 後一路做到合併）、`_global.md` §2「Git 操作權限」（流程用到的指令不用先問）。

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
