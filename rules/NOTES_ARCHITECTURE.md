# NOTES_ARCHITECTURE — 外部筆記契約與不變式（通用層）

> **這份檔案是什麼**：專案外部筆記的「契約」。內容是制度（SESSION_LOOP／`/setup`／`/ko`／`/audit-workflow`）對筆記的全部需求，加上任何結構都要守的不變式。
> **具體結構不住這裡**：目錄長什麼樣、骨架怎麼建、收尾搬什麼，由專案選用的**筆記 profile**（`skills/notes-<名>/SKILL.md`）回答；專案用哪個寫在個人層 `setup:notes_profile`。
> ⚠️ **既有專案的目錄與其 profile 不符＝正常（可能尚未遷移）——不得擅自遷移、改名或重排**；
> 遷移一律走該專案筆記目錄的 migration playbook＋使用者拍板，ko／日常 session 只照現行結構讀寫。
> **與行為規則的分工（防雙源）**：本檔只管「契約與不變式」；狀態單源／同步掃描／
> 壓縮儀式／換窗等行為條文的權威在 `rules/COLLABORATION_PROTOCOLS.md` §1~§3——本檔不重複、只接線（§5）。

## 1. 設計原則（改結構前先讀，這些是不變式）

1. **弱模型的專注力由「進入視野的檔案大小」決定**，不是由「請只看某段」的指示決定——日常工作面只給一個小檔（例如 sprint 檔，~30 行級）。
2. **狀態單源＋單一居所**：一個待辦項同一時間只住一個檔；進 sprint＝剪下貼上、關 sprint＝歸檔或退回——狀態不同步在物理上不可能發生（條文見協定 §1 規則 2）。
3. **指示與工件同居（co-locate）**：操作配方寫在被操作的段落旁（例：現況段頂的重生步驟），弱模型不需記憶、不需翻規範。
4. **按需生長**：起手只建 profile 第 5 欄列的骨架；其餘資料夾等到第一次用到才建——預建的空結構只會爛掉。
5. **點時快照標日期**：敘事性「現況」段落（主檔現況段、`HANDOFF.md` 人工段的「現況」）永遠標日期、允許過期；即時狀態只查狀態權威檔。
6. **同一筆記目錄同一時間只有一個 session 寫入（落帳 session）**：併行 worktree 要嘛共用一個 sprint 且只有一個 session 落帳，要嘛各開 sprint。細則與戳記安全網見協定 §5-1 第 6～7 條；誰寫筆記（subagent 不寫）見 `MODEL_DISPATCH.md` §1。

## 2. 筆記契約（八欄；每個 profile 都要回答）

| # | 欄位 | 必填 | 誰讀 |
| --- | --- | --- | --- |
| 1 | 四類筆記候選（定案／踩坑／狀態變更／新待辦，定義在 `MODEL_DISPATCH.md` §1）各寫去哪 | ✓ | 指揮官落帳（`SESSION_LOOP.md` §4） |
| 2 | 狀態權威檔（可與第 1 欄「狀態變更」同檔）；保鮮掃描的比對錨點住這裡 | ✓ | 協定 §1 規則 2；`/audit-workflow` |
| 3 | 點時現況住哪＋重生配方 | ✓ | milestone 收尾（`SESSION_LOOP.md` ⑤） |
| 4 | 退役留底區（沒有就寫「無」＋被擠出的內容怎麼處理） | ✓ | 收尾歸檔 |
| 5 | 初始骨架：`/setup` 建完 `HANDOFF.md` 後還建哪些檔＋各檔範本；HANDOFF 留不留「待辦」段 | ✓ | `/setup` |
| 6 | 收尾歸檔動作：關 sprint／收批時搬什麼去哪 | ✓ | `SESSION_LOOP.md` §3 第 2 步 |
| 7 | 人的入口檔（筆記目錄 README 或其他） | ✓ | 使用者、弱模型 |
| 8 | 保鮮掃描範圍（現役／排除） | 選填，缺省＝筆記目錄全部現役 | `/audit-workflow notes` |

### 2-1 筆記目錄放哪、進不進版控（所有 profile 共用）

- **預設位置＝與主 checkout「同層」**：`<主 checkout 的上一層>/<project>-note/`（目錄名一律 `<project>-note/`）。
  放 repo 外的理由：筆記是 untracked 檔，放在 repo 內時 `git worktree add` 出來的工作目錄看不到它，專案的 lint／prettier／文件檢查工具也可能把它當原始碼掃。
- **預設不進版控。** 位置與版控兩項**都由使用者決定**（`/setup` 必問，問法見 `skills/setup/SKILL.md` 第 2 步），不得替使用者決定。
- **筆記放在專案 repo 內又不進版控時**：用專案的 `.git/info/exclude` 排除，**不要改 `.gitignore`**——`.gitignore` 會入版控，把個人筆記痕跡帶進團隊 repo。要進版控，就讓筆記目錄自己 `git init` 成獨立 repo，不掛進專案 repo。
- **路徑的唯一真相來源＝本機設定檔 `agent-relay-kit.local` 的 `notes_dir.<專案名>`**（每台電腦各一份，放在工具包資料夾旁邊、不進版控；位置、格式、允許的鍵見 `templates/agent-relay-kit.local.template`；讀寫一律經過 `tools/machine-paths.sh`；由 `/setup` 填）。`/ko`、`/audit-workflow` 與 HANDOFF 相關 hook 都從那裡讀路徑。其他檔只放指標，不重複寫路徑。
  - 為什麼不放個人層：個人層常在多台電腦間共用（同一個 repo），各台的使用者名稱與目錄結構不同，寫進去的路徑在另一台會指到不存在的地方。
  - 兩台相同的設定仍住個人層：`setup:notes_vcs` 記是否進版控、`setup:notes_profile` 記用哪個 profile（有個人層母本目錄的話，改母本 `<專案>/PERSONAL.md`）。個人層舊版留下的 `setup:notes_dir` 行已不讀。
- **個人層檔案本身不跟筆記目錄走，固定住 `~/.claude/personal/`**：專案 repo 的 `CLAUDE.md` 末行 `@~/.claude/personal/<專案名>.md` 入團隊版控、同事也拿到；如果個人層跟著各人自選的筆記位置走，那一行就得寫每個人不同的絕對路徑並 commit 進團隊 repo。所以位置固定，`/setup` 不問。

### 2-2 profile 的寫法

- **載體**：`skills/notes-<名>/SKILL.md`。使用者自寫的放 `~/.claude/skills/notes-<名>/`，`/setup` 會掃到。只給單一專案用的，也可以放該專案的 `.claude/skills/`（只有該專案看得到、`/setup` 不會列；⚠️ worktree 不會往上找主 clone 的 `.claude/skills/`，每個 worktree 都要各自建連結，已實測）。
- **frontmatter `description`**：以「筆記 profile：」開頭，一句說結構、一句說適合誰——`/setup` 直接拿來當選項說明。
- **固定節**：`## 契約`（表頭 `| # | 欄位 | 答案 |`，八列照上表順序，必填欄不得留空）＋`## 骨架範本`＋`## 收尾歸檔動作`；其他節自由。
- **只回答、不重寫**：HANDOFF 格式、同步掃描、壓縮儀式等規則只引用協定，不在 profile 裡抄一份。

### 2-3 擴充邊界（profile 不能改的事）

- 四類筆記候選不能增減、改名。
- `HANDOFF.md` 不能換名、不能搬出筆記目錄根，格式照協定 §3。
- `/ko` 的行為不隨 profile 變。
- 要改上面任何一條＝改核心制度的判準，走 `MAINTENANCE_AND_LETTER.md` §一 🟡（先提案再改）。

### 2-4 內建 profile

| profile | 一句話 | 狀態 |
| --- | --- | --- |
| `notes-lite` | 只有 `HANDOFF.md` | `/setup` 預設推薦 |
| `notes-topics` | 一議題一檔、改狀態不搬家；`topics/`＋`history/`＋雙 backlog＋INDEX | 完整架構 |

## 3. 命名慣例

各 profile 自訂（見各 profile 的命名節）。跨 profile 唯一共通：權威定案檔用 `UPPER_SNAKE.md`、會增生的流水帳用 `kebab-case.md`。

## 4. 流程

### 4-1 新專案接入（由 `/setup` skill 執行；弱模型照做、一次 session 完成）

> 怎麼問、寫哪些檔的全文只住 `/setup` skill（`skills/setup/SKILL.md` 第 2、3 步）；位置與版控的判準與理由住本檔 §2-1。本節只列順序，不重抄。

1. **決定位置與版控、落帳、建目錄**：由 `/setup` 執行。問完才動手；使用者沒明確回答就用預設值，不追問第二次。其餘資料夾**不預建**（原則 4）。
2. **照 profile 建骨架**：Read 專案 `setup:notes_profile` 指的 skill，照它的契約第 5 欄與「骨架範本」節建檔（需要使用者拍板的，例如 Phase 劃分，照該節的步驟問）。

### 4-2 收尾與收批

- 每個 session 的收尾清單＝`SESSION_LOOP.md` §3；其中「歸檔」那步照 profile 契約第 6 欄做。
- milestone 收尾＝`SESSION_LOOP.md` ⑤；現況重生照 profile 第 3 欄的配方。

## 5. 行為規則接線表（權威在協定，這裡只索引）

| 要做什麼 | 看哪裡 |
| --- | --- |
| 狀態怎麼寫、寫完筆記的同步掃描 | `COLLABORATION_PROTOCOLS.md` §1 規則 2 |
| 主檔超 500 行的壓縮儀式 | 同上 §2 |
| `HANDOFF.md` 格式、硬上限、存放 | 同上 §3 |
| 筆記相關派工的驗收條件寫法 | `TESTING.md` §1＋`DELEGATION_TEMPLATES.md` |

## 變更紀錄

| 日期 | 變更 |
| --- | --- |
| 2026-10-26 | 新增 §2-1「筆記目錄放哪、進不進版控」；§4-1 步驟 1 拆成 1-a～1-d：位置預設與主 checkout 同層（避開 worktree 看不到筆記、專案工具掃到筆記）、版控預設不進，兩者皆須先問使用者；路徑落帳於 `PERSONAL.md`。（緣起：使用者接入新專案，原本只有作者專案的寫死路徑、沒有通用規則。） |
| 2026-10-30 | 換窗自 sprint 檔 🔔 段獨立成 `HANDOFF.md`（協定 §3 為權威）；§2 樹加 HANDOFF、§2-1 路徑真相來源改個人層 `setup:notes_dir`、§4-1 步驟 1 改由 `/setup` 執行＋lite/full 分流、§4-2 與收批清單同步。（緣起：公開化第一批，設計定案見使用者 checklist C-0-2。） |
| 2026-10-28 | 保鮮掃描 R7 修正：§一-5-1 引用處（原「`check-doc-refs`」）改為實際指令 `node tools/checkDocRefs.mjs`。 |
| 2026-11-12 | 改為「契約＋不變式」（筆記 profile 化那一批）：新增 §2 八欄契約、§2-2 profile 寫法、§2-3 擴充邊界、§2-4 內建 profile；原 §2 檔案樹、§3 命名、§4-1 步驟 2～6、重生配方、§4-2 sprint 生命週期與收批清單原樣搬進一支專案專用的 profile skill（後來移出本 repo，見下一列）；§1、§2-1、§4-1 步驟 1、§5 保留。 |
| 2026-11-16 | §2-2 補「單一專案用的 profile 可放專案 `.claude/skills/`」；§2-4 一支專案專用的 profile 改為作者私有、移出本 repo（佈署在專案層）。（緣起：skill 第一階段遷移，非核心 skill 移到作者私人 skill repo。） |
| 2026-11-20 | §2-1 補「個人層檔案固定住 `~/.claude/personal/`、不跟筆記目錄走」的理由（團隊 CLAUDE.md 的 import 行入版控，路徑不能因人而異）。緣起：公開化 checklist 長期資訊搬家，原理由只記在 checklist。 |
| 2026-11-24 | 內文日期瘦身（CODING_STYLE §6-1）：修改足跡標籤（〔…立／增訂／定〕）刪除；正反例與實證留事件、刪日期；查證錨點留出處與版本號、刪日期；只剩歷史的子句刪除。 |
| 2026-11-30 | 保鮮掃描修正（收斂雙源）：§4-1 步驟 1 的四小點（問位置、問版控、落帳、建目錄）縮成一句指標，問法與寫檔步驟的全文只住 `/setup` skill；`.git/info/exclude` 不改 `.gitignore` 的理由搬到 §2-1。 |
| 2026-11-30 | 保鮮掃描修正：§2-3 改契約的分級由 🔴 改 🟡（MAINTENANCE §一-1 的 🔴 只收佈署管線）；§2-4 刪掉不隨核心發佈的作者私人 profile 那一列。 |
| 2026-12-07 | 公開化去識別（第 3 批）：正文殘留的作者專案事件、內部名稱與重構用語改成通用說法或標示意（事件教訓不變）；公開前一次性例外：變更紀錄舊列裡的專案名稱與重構用語一併改泛稱（上線後恢復「歷史不回寫」）。 |
| 2026-12-09 | 變更紀錄舊列裡的私人 profile 名與內部批次代號改泛稱（公開前一次性例外）。 |
| 2026-12-30 | §2-1 路徑的唯一真相來源改成本機設定檔 `agent-relay-kit.local`（每台電腦各一份、放工具包旁邊、不進版控，經 `tools/machine-paths.sh` 讀寫）；個人層只留兩台相同的 `setup:notes_profile`／`setup:notes_vcs`，舊的 `setup:notes_dir` 行不再讀。緣起：個人層在多台電腦共用，寫進去的絕對路徑在另一台不存在。 |
