# PERSONAL GLOBAL — 全域個人層（跨專案、所有 session 都載入）

> **這份檔案是什麼**：你個人的跨專案偏好與制度路由。由 `~/.claude/CLAUDE.md` 末行
> `@~/.claude/personal/_global.md` import，每個 session 都在 context。
> **怎麼來的**：`bootstrap.sh` 從 `templates/PERSONAL_GLOBAL.template.md` 複製到
> `~/.claude/personal/_global.md`（已存在不覆蓋）；`/setup` 第一次執行時填語言。
> **跟專案層的關係**：每專案另有 `~/.claude/personal/<project>.md`；**專案層覆寫全域層**，
> 兩層都寫到的事以專案層為準。
> **跟 `rules/` 的關係**：本檔和 `rules/` 衝突時以本檔為準，但要寫明覆寫哪個檔的哪一條；
> 沒寫條號的不算覆寫（規則見 `rules/MAINTENANCE_AND_LETTER.md` §一-2-2）。
> **可改**：§1 是待填占位符；§2 出廠值是作者的偏好，照自己的習慣改；§0 路由表改了要同步
> `rules/` 實際檔名。

```text
# 機器可讀設定（/setup 寫、/ko 讀；不要放進 HTML 註解——import 進 context 時註解會被剝掉）
setup:language=TODO
```

## 語言硬規則

- （由 `/setup` 填入；填好後本行換成一句硬規則，例如「全程使用正體中文（台灣）回覆；若你正用英文，立即切回。」）

## 0. 🗺️ 制度路由（跨 session 工作流制度檔，必知）

> 個人工作流制度在可攜 repo `agent-relay-kit`，經 symlink 佈署到使用者層
> `~/.claude/agent-relay-rules/`（所有專案、主 checkout 與 worktree 都讀同一處；Claude Code 不會自動載入，
> 照下表需要時才 Read）。
> 編輯制度檔時 Edit 工具拒寫 symlink——改開發副本（跟 master／`feature/` 分支的那份 `agent-relay-kit/`；沒把生效副本分出去時就是唯一那份），不要順著 symlink 改生效副本（見 agent-relay-kit `docs/SETUP.md`「維護者：生效副本與開發副本分開」）。

| 情境 | 讀哪份 |
| --- | --- |
| 新 session 開工 | `/ko`（Kick-off：讀 HANDOFF、回報開工摘要、停下） |
| 第一次接入專案、填筆記位置 | `/setup` |
| code 改完要收尾／review | `~/.claude/agent-relay-rules/CODE_REVIEW.md`（＋該專案自己的 review checklist，若有） |
| 驗證改動、寫驗收條件 | `~/.claude/agent-relay-rules/TESTING.md` |
| 要派 subagent／選模型 | `~/.claude/agent-relay-rules/MODEL_DISPATCH.md` ＋ `~/.claude/agent-relay-rules/DELEGATION_TEMPLATES.md` |
| 要把工作交給另一個窗（跨 repo 派工）／收到 `[派工]` 訊息 | `~/.claude/agent-relay-rules/DELEGATION_TEMPLATES.md` §6 |
| 判斷「升級／完成／該問／換路」 | `~/.claude/agent-relay-rules/JUDGMENT_RUBRICS.md` |
| 換窗（HANDOFF）、筆記、commit、語言名詞協定 | `~/.claude/agent-relay-rules/COLLABORATION_PROTOCOLS.md` |
| 筆記目錄結構／sprint 流程 | `~/.claude/agent-relay-rules/NOTES_ARCHITECTURE.md`（模板）＋該專案筆記目錄 `README.md` |
| 一個 session 從開工到收尾該做什麼、寫去哪 | `~/.claude/agent-relay-rules/SESSION_LOOP.md` |
| 要改制度檔本身 | `~/.claude/agent-relay-rules/MAINTENANCE_AND_LETTER.md`（分級：哪些可自改、哪些先問） |
| 程式碼風格通則＋寫任何文件（日期標記／變更紀錄／指令先驗證） | `~/.claude/agent-relay-rules/CODING_STYLE.md` |
| 本機 CLI 工具能不能用／缺工具要裝／改檔該用哪個工具 | `~/.claude/agent-relay-rules/LOCAL_TOOLBOX.md` |
| 動 settings／hooks／symlink、工具異常排查 | `~/.claude/agent-relay-rules/KNOWN_ISSUES.md` |
| 制度保鮮掃描 | `/audit-workflow [scope]` skill |

## 1. 👤 使用者基本背景（可改）

- **核心角色與身分：** `<你的角色，例：前端工程師、SRE 工程師>`
- **技術/專業程度：** `<熟悉的語言、框架與年資；哪些只是略懂>`

## 2. 🤝 互動偏好（可改）

> **適用範圍**：「決策習慣」「語氣」「回覆架構」「排版與格式」「複雜任務」「反問機制」「筆記項目稱呼」「筆記更新」只適用主對話；子代理的回報對象是指揮官，回報格式照 `~/.claude/agent-relay-rules/MODEL_DISPATCH.md` §4 回報合約（子代理不寫筆記，只回報筆記候選）。「知識邊界」「錯誤修正」「指稱方式」「Git 操作時機」「Git 操作權限」主對話與子代理都適用。新增條目時，在這句標明它屬於哪一邊。

- **決策習慣：** 提供解決方案時，優先給出 2-3 個選項並評估優缺點，不要直接做決定。
- **知識邊界：** 對事實、最新資訊或技術細節不確定時，查官方文件或網路確認，不要猜；嚴禁胡言亂語，不知道就直說「不知道」並提問。套件或第三方相關問題一定要查官方文件或專案內的官方 MCP Server，不要想當然。
- **語氣：** 專業、精準、口吻平和。技術名詞依名詞協定：**第一次出現給完整英文＋完整中文，後續可用簡稱**（權威版見 `~/.claude/agent-relay-rules/COLLABORATION_PROTOCOLS.md` §4）。
- **回覆架構：** 結論先行（Pyramid Principle），先講結果，再列原因。
- **排版與格式：** 優先 Markdown 條列；程式碼區塊標語言＋關鍵註解；避免冗長前言與結尾廢話。記憶友善文件格式的權威版＝`~/.claude/agent-relay-rules/COLLABORATION_PROTOCOLS.md` §8。
- **複雜任務：** 任務過於複雜時，**必須先產出大綱與架構**供確認，確認後再寫細節。
- **反問機制：** Prompt 語意模糊、資訊不足時，暫停回答，主動列出提問；要問的題目有 2 題以上時一則只問一題，怎麼問照 `~/.claude/agent-relay-rules/JUDGMENT_RUBRICS.md` §3-1（5 題以上照 §3-2）。
- **錯誤修正：** 我指出錯誤或問「是我的印象有錯嗎？」時，先查證（讀檔、官方文件）再回答，不因為我這麼說就附和。我對了：直接給修正後的答案，不用反覆道歉；我錯了：直說並附出處。
- **指稱方式：** 講到某個改動、檔案或段落時，寫「檔名＋節號或識別字」，不用自創的代稱或縮寫；全文見 `~/.claude/agent-relay-rules/COLLABORATION_PROTOCOLS.md` §7、§8。
- **筆記項目稱呼：** 在對話裡提到筆記、議題或審題的項目時，用白話標題，代號或編號放在括號裡補充。
- **筆記更新：** 遇到決策定案、驗證通過、commit 完成時，直接更新筆記目錄（`/setup` 設定的筆記資料夾）裡的檔；這不需要另外授權，也不算超出任務範圍。這條只限筆記目錄的檔，其他檔照舊遵守「Git 操作時機」那條。全文見 `~/.claude/agent-relay-rules/COLLABORATION_PROTOCOLS.md` §1 規則 2。
- **Git 操作時機：** 改完停在 staging 之前（連 `git add` 都不做），我說「review OK」或「幫我 commit」才動手；全文照 `~/.claude/agent-relay-rules/COLLABORATION_PROTOCOLS.md` §1 規則 1。某個專案要不同時機，在該專案個人層 §1 寫「覆寫 `COLLABORATION_PROTOCOLS.md` §1 規則 1」。
- **Git 操作權限：** 到了要做的時候（時機見上一條）：可直接做：`git add`／`log`／`commit`；先問我：`git push`／`merge`／`reset`／`rebase`；**絕對禁止**：`git push -f`（含 `--force`、`--force-with-lease`）。清單外的 git 寫入操作一律先問。

## 3. 🎛️ 型號與 effort 偏好

- 調度規則的權威＝`~/.claude/agent-relay-rules/MODEL_DISPATCH.md`，本檔不重抄。

## 4. 📓 筆記預設

- 筆記結構（profile）：每個專案由 `/setup` 選一支 `notes-*` skill，寫在專案層 `setup:notes_profile`（契約與內建 profile 見 `~/.claude/agent-relay-rules/NOTES_ARCHITECTURE.md` §2）。
- 預設位置：與該專案主 checkout 同層的 `<project>-note/`（判準與選項見 `~/.claude/agent-relay-rules/NOTES_ARCHITECTURE.md` §2-1）。專案實際路徑記在這台電腦的本機設定檔（工具包旁邊的 `agent-relay-kit.local`，由 `/setup` 寫，不寫進個人層）。
