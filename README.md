# agent-relay-kit

讓 AI 代理照規矩接力做事的工作制度（要安裝）：開工先讀交接、換窗交棒、跨視窗與代理之間的交接，都有固定的規矩與模板，判斷寫成可驗證、可稽核、會保鮮的制度檔。

這裡的「接力」指協作流程的規矩，不是傳訊程式：訊息靠 Claude Code 內建的跨 session 功能傳遞，本 repo 不提供通訊程式或協定。目前實作在 Claude Code。

狀態：維護中

[English](README.en.md)｜繁體中文

## 畫面

![終端機裡的開工摘要：一張三列表格，列出現況、下一步與要注意的事](docs/ko-checkin.png)

新 session 打 `/ko` 後，模型先實讀換窗檔與它指名的檔案，回報這張開工摘要（現況、下一步、要注意的事）才開工，你看得到它接的是哪件事。空白處是遮掉的內容。

## 功能

這套制度最核心的三件事：

- **開工先讀交接**：開新 session 時用 `/ko` 實讀換窗檔 `HANDOFF.md` 與必讀檔，回報開工摘要（現況、下一步、要注意的事）後停下等指示
- **規則異動分三級**：依 🟢 可自行改／🟡 先提案／🔴 不碰，規範誰能改制度檔、改之前要做什麼
- **規則寫判準與理由**：寫清楚什麼情況適用、為什麼；例子只在改寫自實際事件、或光看判準會誤解時，附在那條規則旁邊

其他功能：

- 用 `/setup` 接入專案：問回覆語言、筆記結構（profile）、筆記位置，建好換窗檔與筆記骨架
- 用 `/audit-workflow` 掃描制度檔、外部筆記、專案文件裡的過期資訊，只回報、不自行修改
- 多人協作專案的文件判準：專案裡有不同角色的文件時，規定模型主動讀哪些、讀到的算不算數（例：別的角色的分批表不能當自己的排程）；專案路徑寫在個人設定的「文件地圖」
- 用 hooks 在新任務前要求先交需求卡、開場掃描設定檔裡的明文機密、擋下 `sed -i`、直接呼叫 `python` 與 git force push
- 用 `bootstrap.sh` 以 symlink（符號連結）把制度佈署到多個專案，個人設定與團隊設定分開
- 已知限制：規則內文以繁體中文撰寫；hooks、skills、`CLAUDE.md` 自動載入等機制只在 Claude Code 生效

## 我負責的部分

- 全部由我獨立完成：制度設計與取捨、規則的拍板與驗收、實際專案中的導入與修正；撰寫過程使用 AI 輔助工具。

## 使用技術

- Claude Code：`CLAUDE.md`、skills、subagents、hooks、settings
- Bash：所有腳本以 macOS 內建的 bash 3.2 相容寫法撰寫
- jq：hooks 解析 Claude Code 傳入的 JSON
- Node.js：文件引用檢查與兩語系 README 結構比對（`tools/`，零依賴）
- GitHub Actions：每個 PR 自動跑文件引用與 README 結構檢查、markdownlint、shellcheck、hooks 回歸測試，以及 bootstrap 冒煙測試（Linux bash 5＋macOS 內建 bash 3.2）；Dependabot 每週更新 Actions 版本
- Markdown：制度檔、skill、範本

## 為什麼這樣做

- **開工先回報摘要**：只貼半段換窗指令、模型沒實讀就開工，實際發生過。所以 `/ko` 規定先實讀換窗檔與必讀檔，再回報現況、下一步、要注意的事，讓使用者在開工前看得到模型接的是哪件事。代價是每次開工多一步。
- **規則異動分三級**：制度檔透過 symlink 即時生效，改壞一條會同時影響所有專案的 session。所以只有追加踩坑條目、修錯字這類可自行改；改判準要先給 diff 提案；佈署腳本與 hooks 結構要使用者明確授權。
- **寫判準與理由，不靠堆例子**：「保持高品質」這類抽象句無法執行。規則要寫什麼情況適用、為什麼，模型碰到沒寫到的情況才判斷得出來；例子重述條文只會多佔 context，所以只在改寫自實際事件或容易誤解時附。
- **個人設定不住在這個 repo**：同一套制度要服務多個專案，個人偏好又不該進團隊版控。所以個人設定放在另外的目錄，由 `bootstrap.sh` 以 symlink 佈署；沒有個人設定的人直接從 `templates/` 複製範本。
- **不打包成 Claude Code plugin**：plugin 無法佈署 `rules/` 與個人設定的 `@import`，而且會讓所有斜線指令加上命名空間而改名，所以核心維持用 `bootstrap.sh` 佈署。

## 安裝與執行

### 環境需求

- macOS（作者的使用環境；腳本以內建 bash 3.2 相容撰寫）。Linux 也可以：CI 在 Linux（bash 5）上跑同一套 bootstrap 冒煙測試
- Claude Code（照官方說明安裝）
- git、jq
- Node.js（選用）：只有 `tools/` 的文件檢查工具需要，日常使用不必安裝

### 安裝步驟

```bash
git clone https://github.com/pollyPO1986/agent-relay-kit.git
cd agent-relay-kit
./bootstrap.sh my-app ~/projects/my-app
```

`my-app` 換成你的專案名稱，`~/projects/my-app` 換成該專案的資料夾路徑。畫面出現一排「🔗 建立」「📄 建立」或「✅ 已就位」就是佈署成功；腳本可以重複執行，目標位置已有舊檔時會先備份再接上（少數例外見 `docs/SETUP.md` 第 3 步）。最後出現「`.claude/settings.local.json` 未被 gitignore」的提醒時，把這個路徑加進專案的 `.gitignore`（個人設定不進專案版控）。

接著在專案根目錄的 `CLAUDE.md` 最後一行加上 `@~/.claude/personal/my-app.md`（`my-app` 同上；沒有 `CLAUDE.md` 就新建一個）。這行讓 Claude Code 載入你的專案個人設定，同事的電腦沒有這個檔會直接略過；少了這行，`/setup` 會停下來請你補。

接著把 `user-settings-fragment.json` 的 `permissions.allow`、`permissions.ask`、`hooks` 三項合併進 `~/.claude/settings.json`（保留既有設定，不要整檔覆蓋），合併後重開 Claude Code session 才會生效。最省事的做法：bootstrap 跑完若列出還沒合併的項目，下面會印一行合併指令（先備份、只補缺的、`settings.json` 不存在時改成建立），看過後複製貼到終端機，再重跑 bootstrap 確認出現 ✅；也可以照安裝說明第 4 步請 Claude Code 代為合併。新電腦從零建置、建置後驗證、個人設定的版控模式，完整步驟見 [安裝與佈署說明（docs/SETUP.md）](docs/SETUP.md)。

## 使用方式

- 第一次在專案裡開 Claude Code，輸入 `/setup`，回答語言、筆記結構與筆記位置。
- 之後每次開新 session，輸入 `/ko`，看到開工摘要就可以交代工作。
- 階段收尾或大改設定之後，輸入 `/audit-workflow` 掃描過期資訊。
- 有自己的個人設定目錄時，先設定環境變數 `PERSONAL_SETTINGS_DIR` 指向它，再執行 `./bootstrap.sh --adopt <專案名> <專案路徑>` 收編既有的個人設定。

## 資料夾結構

```text
rules/                       跨專案的協作制度（協作協定、判準、派工模板、工具踩坑等）
skills/                      斜線指令：/ko、/setup、/audit-workflow 與筆記結構 notes-lite、notes-topics
agents/                      自訂 subagent（code-reviewer：用專案的 review checklist 逐項審 diff）
hooks/                       Claude Code hooks 腳本（需求卡、換窗快照、機密掃描、指令守門）
templates/                   個人設定（含文件地圖）與換窗檔 HANDOFF.md 的範本
tools/                       文件引用檢查、兩語系 README 結構比對與每月用量盤點
docs/                        安裝說明、設計說明、Claude Code 機制、可攜性指南與發版規則
tests/                       給維護者用的回歸測試（指令守門、hooks、bootstrap 冒煙）；只是使用工具包不需要跑
.github/                     CI 設定、Dependabot、Issue 表單
bootstrap.sh                 佈署腳本
user-settings-fragment.json  要合併進使用者層 settings.json 的設定片段
```

## 延伸閱讀

- [安裝與佈署說明（docs/SETUP.md）](docs/SETUP.md)：佈署模型、個人層母本目錄、新電腦建置、日常什麼時候跑哪個指令、接入新專案
- [設計與名詞說明（docs/CONCEPTS.md）](docs/CONCEPTS.md)：定位、檔案結構、核心名詞、現行流程重點、自訂筆記 profile、可攜性
- [Claude Code 機制說明（docs/CLAUDE_CODE_MECHANICS.md）](docs/CLAUDE_CODE_MECHANICS.md)：CLAUDE.md、skill、subagent、hook 各自何時載入、佔多少 context
- [制度維護規則（rules/MAINTENANCE_AND_LETTER.md）](rules/MAINTENANCE_AND_LETTER.md)：哪些可以自行改、哪些要先提案、教訓寫回哪裡
- [發版規則（docs/RELEASING.md）](docs/RELEASING.md)：版號怎麼定、怎麼發版（給維護者）；使用者升級時看 GitHub Release 說明裡的「升級須知」，要固定某個版本見安裝說明的「釘住版本」
- [可攜性指南（docs/PORTABILITY_PLAYBOOK.md）](docs/PORTABILITY_PLAYBOOK.md)：要搬到其他 AI 工具（AGENTS.md 系、Gemini CLI、Cursor…）時，先標出綁定 Claude Code 的段落，再照標記逐一改寫

## 貢獻方式

歡迎 fork 後改成自己的制度。這是個人制度，不接受 pull request；Issue 只收問題回報。

## 作者與聯絡

PollyPO-Lee（前端工程師）｜[agent-relay-kit GitHub repo](https://github.com/pollyPO1986/agent-relay-kit)

## 授權

MIT，詳見 [LICENSE](LICENSE)。
