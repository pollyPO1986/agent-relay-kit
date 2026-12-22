# CONCEPTS — 設計、名詞與流程重點

> **這份檔案是什麼**：agent-relay-kit 的設計說明：定位、檔案結構、核心名詞、現行流程重點、筆記 profile、可攜性、維護入口。
> 安裝與佈署步驟在 `docs/SETUP.md`；總覽在 repo 根目錄的 `README.md`。

## 定位

> **定位一句話**：`agent-relay-kit` 是 **workflow knowledge bank（工作流知識庫）**——只放「怎麼協作、怎麼驗證、怎麼判斷」的制度。
> 專案技術事實住該專案 repo 的 `docs/`（team knowledge）、進行中的工作知識住各專案外部筆記（project knowledge bank）、
> memory、全域個人層 `_global.md` §0 與各專案 PERSONAL.md §0 只是入口索引（只放指標）。四層合起來才是完整的 knowledge bank；東西該放哪見下方「歸層口訣」。

## 結構

```text
agent-relay-kit/
├── README.md                       ← 總覽：是什麼、最短安裝、延伸閱讀
├── README.en.md                    ← README.md 的英文譯本（母本是 README.md；改 README.md 要同步改這份）
├── CLAUDE.md                       ← 本 repo 的 session 入口條款（開在這個資料夾的 AI 先讀這份）
├── bootstrap.sh                    ← 冪等 symlink 佈署腳本（多專案：./bootstrap.sh <專案名> [目標路徑]；收編個人層：--adopt）
├── user-settings-fragment.json     ← 使用者層設定片段（permissions.allow／permissions.ask／hooks，內容見片段 `_comment`；合併進 ~/.claude/settings.json）
├── .github/workflows/doc-refs.yml  ← CI：每個 PR 與 push 到 master 時跑 checkDocRefs（只掃本 repo）與 checkReadmeSync，文件引用斷掉或兩語系 README 結構不同步就失敗
├── .github/workflows/markdown-lint.yml ← CI：同樣時機跑 markdownlint-cli2，只檢查 Markdown 格式、不改檔
├── .github/workflows/shell-checks.yml ← CI：同樣時機跑 shellcheck（bootstrap.sh、hooks/、tools/、tests/）、bash-guard 回歸測試、bootstrap 冒煙測試（另開 macOS job 用內建 bash 3.2 再跑一次）
├── .github/dependabot.yml          ← 每週檢查 workflow 用到的 Actions 有沒有新版，有就開一個 PR（連 SHA 與版本註解一起更新）
├── .github/ISSUE_TEMPLATE/         ← Issue 表單：只有「問題回報」一種（中英並列），關閉空白 Issue
├── .markdownlint-cli2.jsonc        ← 上面那道格式檢查的規則開關（每條關掉的規則都寫了理由）；只給 CI 用、不佈署到專案
├── templates/                      ← 個人層範本（PERSONAL_GLOBAL／PERSONAL_PROJECT；沒有個人層母本目錄時 bootstrap 從這裡複製真檔）＋ HANDOFF 範本（`/setup` 建換窗檔用）
├── hooks/                          ← hooks 腳本（筆記模組：PostCompact 寫 HANDOFF 自動快照、SessionStart(compact) 提醒先讀 HANDOFF；需求卡：SessionStart／UserPromptSubmit 注入 task-card；機密掃描：SessionStart 掃 settings 與 MCP 設定的明文機密；指令守門：PreToolUse 攔 sed -i、perl -i、裸呼叫 python 與 git force push；子代理硬規則：SubagentStart 注入 subagent-rules.md；由 user-settings-fragment.json 以 $HOME/.claude/agent-relay-hooks/<腳本> 這個固定入口掛載）
├── tools/                          ← 個人工具（checkDocRefs.mjs 文件引用機械檢查、checkReadmeSync.mjs 兩語系 README 結構比對、token-usage.sh 用量盤點；零依賴）
├── tests/                          ← 回歸測試，給維護者用；只是使用工具包不需要跑（改了 hooks/ 或 bootstrap.sh 才要跑，見 tests/README.md）：bash-guard（bash-guard-cases.tsv＋run-bash-guard-tests.sh）、hooks（run-hook-tests.sh：換窗快照三支、需求卡、開場機密掃描）、bootstrap 冒煙測試（run-bootstrap-smoke.sh）；hooks 與 bootstrap 兩支在暫存目錄跑；CI 的 shell-checks 會跑；不佈署
├── docs/                           ← 安裝佈署說明、設計說明、PR 範本（給人看；非制度檔、不佈署、不進 symlink）
│   ├── SETUP.md                    ← 安裝、佈署模型、個人層母本目錄、新機建置、日常使用時機、接入新專案
│   ├── CONCEPTS.md                 ← 本檔：設計、名詞、流程重點、筆記 profile、可攜性
│   ├── CLAUDE_CODE_MECHANICS.md    ← Claude Code 可組裝零件原理（五種零件的載入時機／context 成本／規則位階；動制度檔前的前置知識）
│   ├── PORTABILITY_PLAYBOOK.md     ← 可攜性手冊（遷移到其他 LLM 工具：先標出綁定 Claude Code 的段落，再照標記改寫）
│   ├── RELEASING.md                ← 版號判準（「不動手會不會壞」四類）、發版步驟、Release 升級須知格式
│   └── PULL_REQUEST_TEMPLATE.md    ← GitHub 開 PR 時自動帶入的內文範本
├── skills/                         ← 使用者層自訂 skills 母本（佈署到 ~/.claude/skills/，跨專案、所有 worktree 生效）
│   ├── ko/SKILL.md                 ← /ko：新 session 開場定向儀式（讀 HANDOFF.md＋核銷回報才開工；不問、缺檔即停）
│   ├── setup/SKILL.md              ← /setup：接入專案的問答入口（語言、筆記 profile、筆記位置；寫兩層個人層、建 HANDOFF.md 與 profile 骨架）
│   ├── notes-lite/SKILL.md         ← 筆記 profile：只有 HANDOFF.md（/setup 預設推薦）
│   ├── notes-topics/SKILL.md       ← 筆記 profile：一議題一檔、改狀態不搬家（topics/＋history/＋雙 backlog＋INDEX）
│   └── audit-workflow/SKILL.md     ← /audit-workflow：制度保鮮掃描（事實清單比對＋物證驗證＋分級回報，拍板才修）
├── agents/                         ← 使用者層自訂 subagent 定義母本（佈署到 ~/.claude/agents/，跨專案、所有 worktree 生效）
│   └── code-reviewer.md            ← 慣例層審查員（唯讀；對 diff 逐項勾稽專案 review-checklist，不做機器層）
├── rules/                          ← 通用層（換專案仍成立的制度；佈署到 ~/.claude/agent-relay-rules，照路由表按需讀取）
│   ├── COLLABORATION_PROTOCOLS.md  ← commit/筆記/換窗/語言/worktree/套件協定
│   ├── CODING_STYLE.md             ← 註解/CSS kebab/SCSS 分組/colocation
│   ├── CODE_REVIEW.md              ← /code-review 時機表＋審查兩層制
│   ├── TESTING.md                  ← 驗收條件先行＋驗證手段箱（有無測試框架皆可執行）
│   ├── MODEL_DISPATCH.md           ← 派 subagent/選型號 effort/升降級/驗證不自驗
│   ├── DELEGATION_TEMPLATES.md     ← 一次性派工模板（搜尋/實作/重構/研究/驗收；固定角色改用 agents/）＋跨 session 派工
│   ├── NOTES_ARCHITECTURE.md       ← 外部筆記契約與不變式（制度對筆記的八項需求；具體結構由筆記 profile skill 回答）
│   ├── SESSION_LOOP.md             ← 一個 session 的完整迴圈（/ko→工作中→收尾→milestone 收尾）＋筆記候選「觸發→目的地」對照表
│   ├── JUDGMENT_RUBRICS.md         ← 升級/完成/該問/換路/品質底線 判準＋正反例
│   ├── KNOWN_ISSUES.md             ← 工具層已知限制與踩坑（動 settings/hooks/symlink 前先看）
│   ├── LOCAL_TOOLBOX.md            ← 本機 CLI 工具白名單、缺工具怎麼辦、改檔該用哪個工具
│   └── MAINTENANCE_AND_LETTER.md   ← 制度維護分級＋給未來 session 的信
```

個人層（只屬於你的偏好與專案個人設定）**不住本 repo**，見 `docs/SETUP.md`「個人層母本目錄」。

**歸層口訣（知識歸位拆分）**——東西該放哪，三句話：

- **跨專案的個人制度** → `rules/`
- **單一專案的個人習慣** → 專案個人層 `PERSONAL.md`（住個人層母本目錄或 `~/.claude/personal/`）
- **專案技術事實** → 該專案 repo 的版控（root
  `CLAUDE.md`＋`project-facts.md`／`review-checklist.md`（放在專案 `docs/` 底下，位置由團隊決定）；本 repo 不存放專案事實）
- 拿不準該放團隊 repo 還是個人層 → 五類判準與「刻意並存不算雙源」見 `rules/MAINTENANCE_AND_LETTER.md` §一-2-1

## 核心名詞（全 repo 通用）

> 這三個名詞貫穿全文；後面「現行流程重點」與其他各節都會直接沿用，不再重複定義。

- **母本 vs 佈署點**：母本＝本 repo 裡的實體檔案；佈署點＝專案目錄裡 Claude
  Code 實際讀取的位置（只是 symlink 捷徑）。**讀哪邊都行、改一律改母本**（Edit 工具拒寫 symlink，改佈署點會直接失敗）。
- **換窗（session handoff）與 `HANDOFF.md`**：給「下一個全新 session」接續用的檔，住筆記目錄根；人工段（現況＋下一步＋必讀＋警語，≤ 40 行）在上、機器自動快照段在下。`/ko` 讀它開工。語言規則不在這裡、住全域個人層。格式與硬規則見
  `rules/COLLABORATION_PROTOCOLS.md` §3。
- **單一說法原則**：同一條規則全系統只准存在一份「權威版」，其他地方只放指標（一行連結）。看到「依某檔」「見某檔 §N」就是指標——**去讀那份檔，不要期待原地有細節**，也不要把細節抄回來（抄回來＝製造第二套說法，就是未來的健檢問題）。

## 現行流程重點（新手防誤解）

> 這節只講「現在怎麼運作」＋常見誤區＋權威檔指標，不記錄「哪天改成怎樣」的迭代過程（歷史交給
> `git log`）。細則以各權威檔為準（每條都附出處）；有新裁定時直接更新對應條目，不另開日期段落。

1. **外部筆記走「契約＋profile」**：目錄結構由專案選的筆記 profile 決定，換窗一律住 `HANDOFF.md`。權威：`rules/NOTES_ARCHITECTURE.md`。
2. **狀態單源**：進度狀態只住「狀態權威檔」，其他筆記檔不抄一份。權威：`rules/COLLABORATION_PROTOCOLS.md` §1 規則 2。
3. **註解判準**：合併三個月後對讀 code 的人沒用的註解不寫，對 reviewer 說的話放回報。權威：`rules/CODING_STYLE.md` §1。
4. **專案事實與個人習慣分家**：專案技術事實入該專案 repo 版控，個人習慣住個人層兩層，專案層覆寫全域層。權威：`rules/MAINTENANCE_AND_LETTER.md` §一-2-1、`docs/SETUP.md`「接入新專案」。
5. **換窗接續**：開新 session 打 `/ko`，它讀 `HANDOFF.md` 與必讀檔後停下等指示。權威：`skills/ko/SKILL.md`、`rules/COLLABORATION_PROTOCOLS.md` §3。
6. **專案 `CLAUDE.md` 是路由器**：裡面找不到細節是正常的，照全域個人層 `_global.md` §0 路由表跳轉。
7. **skill 文件的修法分流**：工具生成的 skill 禁止手改（更新時整份覆蓋），列入「重生成清單」請使用者重跑工具；手寫的（含本 repo 的 `rules`／`skills`）直接改母本，哪些是生成的寫在該專案個人層。
8. **commit 攔截只是輔助網**：`permissions.ask` 換個指令寫法就攔不到，第一道防線是協定本身。權威：`rules/KNOWN_ISSUES.md` §1。
9. **制度保鮮**：milestone 收尾、大改 harness 後跑 `/audit-workflow`，拍板才修。權威：`rules/MAINTENANCE_AND_LETTER.md` §一-5。
10. **context 壓縮不靠人記得**：hook 自動寫快照並提醒重讀 `HANDOFF.md`。權威：`hooks/README.md`。

## 自訂筆記 profile

筆記不是一套固定結構，而是一張**八欄契約**：任何結構只要答得出契約的八個問題，就能接進 session 迴圈（`rules/SESSION_LOOP.md`）。填好的答案做成一支 skill，專案層一行指定用哪個。內建兩個：`notes-lite`（筆記目錄只有 `HANDOFF.md`）、`notes-topics`（一議題一檔、改狀態不搬家、`topics/`＋`history/`）。契約欄位與 profile 的固定格式見 `rules/NOTES_ARCHITECTURE.md` §2。

**使用者怎麼加自己的 profile，三步**：

1. 在 `~/.claude/skills/` 建 `notes-<自己取名>/SKILL.md`，照八欄契約填答案（用 PARA 就寫 `notes-para`，用 Zettelkasten 就寫 `notes-zettel`）。
2. 到專案開 session 打 `/setup`，它掃所有 `notes-*` skill 列成選項，選了就寫進專案層 `setup:notes_profile=notes-<自己取名>`。
3. 之後 `/setup` 照這支 skill 的骨架建檔、指揮官落帳照它的目的地寫、收尾照它的歸檔動作做、`/audit-workflow` 照它的範圍掃。`rules/`、`/ko`、`SESSION_LOOP.md` 全部不用動。

**擴充的邊界**（刻意的限制）：profile 只能填契約的答案、不能改題目——四類候選不能變五類、`HANDOFF.md` 不能換名字、`/ko` 的行為不隨 profile 變。換 profile 只改「東西寫去哪」，不改「迴圈怎麼跑」；要改題目＝改核心制度的判準，走 `rules/MAINTENANCE_AND_LETTER.md` §一 🟡（先提案再改）。

## 這套制度能帶去別的 AI 工具嗎？（可攜性三層）

> 本 repo 名稱不綁特定工具，目前實作在 Claude Code，但主體是「純 markdown 的工作方法論」，不是 Claude
> Code 專屬格式。若有一天換工具（公司換方案、私人改用別的 LLM），大部分內容搬得走。可攜程度分三層：

| 層 | 意思 | 有哪些（依現況） |
| --- | --- | --- |
| 🟢 直接可攜 | 內容與工具無關，複製過去就能用 | `JUDGMENT_RUBRICS`／`CODE_REVIEW`／`TESTING`／`CODING_STYLE`／`COLLABORATION_PROTOCOLS`／`NOTES_ARCHITECTURE`／`DELEGATION_TEMPLATES` 的方法論本體；外部筆記整套（本來就不在任何工具裡） |
| 🟡 概念可攜、機制要換 | 「做法」在任何有 agent 的工具都成立，但引用的機制是 Claude Code 的，遷移時要換成目標工具的對應物 | `MODEL_DISPATCH`（分層調度、升降級、驗證不自驗＝可攜哲學；`haiku`／`sonnet`／`fable` 別名與 Agent／Workflow 工具＝本家機制）；派工模板裡的 agent 類型名；`agents/*.md`（角色定義的**內容**可攜，YAML frontmatter 的 `tools`／`model` 欄位與 `~/.claude/agents/` 佈署位置＝本家機制） |
| 🔴 綁死 Claude Code | 換工具即失效，整段重寫或捨棄 | `CLAUDE.md` 自動載入與 `@import`、`.claude/skills/`、`settings.json` 的 hooks／permissions、`/ko` 等 slash skill、memory 目錄、`claude --worktree` 慣例、`KNOWN_ISSUES.md` 整份（都是這個 harness 的坑） |

新手判斷口訣：**講「怎麼做事、怎麼判斷」的＝可攜；出現工具名、slash 指令、settings 路徑的＝綁定**。

好消息是主流 CLI agent 工具都有對等的「指令檔」機制——跨工具的浮現標準
`AGENTS.md`（Codex CLI、Cursor 等支援）、Gemini CLI 的 `GEMINI.md`、Cursor 的
`.cursor/rules`——所以 🟢 層近乎複製貼上即可遷移。真要遷移時，照
`docs/PORTABILITY_PLAYBOOK.md` 的「可攜性標注 → 逐標記改寫」流程做，遷移會變成半機械工作。

## 維護

- 怎麼改這些檔（哪些可自改、哪些先問使用者、踩坑寫回哪）→
  `rules/MAINTENANCE_AND_LETTER.md`
- 想在自己的專案改掉某條規則 → 在個人層寫明覆寫哪一條（`rules/MAINTENANCE_AND_LETTER.md` §一-2-2）；
  要大改 `rules/` 本身，請 fork 這個 repo
- 動 settings／hooks／worktree／symlink 之前 → 先看
  `rules/KNOWN_ISSUES.md`（工具層的坑都在這）
