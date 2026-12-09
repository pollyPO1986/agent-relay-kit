# CLAUDE.md — agent-relay-kit（工作憲法 repo）

語言硬規則：全程使用正體中文（台灣）回覆；若你正用英文，立即切回。

## 這個 repo 是什麼

可攜的工作憲法：把高階模型的判斷力外化成制度檔，讓後續（較弱）模型在框架下穩定自主產出。
三層結構：`rules/`＝跨專案通用制度、全域個人層 `~/.claude/personal/_global.md`（語言、偏好、制度路由表；掛進 `~/.claude/CLAUDE.md`）、專案個人層 `~/.claude/personal/<專案>.md`（PERSONAL.md、個人 settings 等）。個人層**不住本 repo**：有自己的個人層母本目錄（見 `docs/SETUP.md`「個人層母本目錄」）就由 `bootstrap.sh` 以 symlink 佈署，沒有就自 `templates/` 複製真檔。
（知識歸位拆分後，專案技術事實已入各專案 repo 版控（專案 root `CLAUDE.md` 與專案 docs）；本 repo 只留憲法。）

⚠️ **這裡的檔案是「線上生效」的**——各專案透過 symlink 直讀本 repo，你的每個 Edit 立即影響所有 session。動手前先確認自己有權限動（見下方異動分級）。

## 開工前必讀（依序）

1. `README.md` — 總覽；結構與名詞見 `docs/CONCEPTS.md`，佈署模型與新機建置見 `docs/SETUP.md`
2. `rules/MAINTENANCE_AND_LETTER.md` §一 — 異動分級（🟢 可自改／🟡 先提案／🔴 不碰），**決定你這次能不能動手**
3. `rules/KNOWN_ISSUES.md` — 動 settings／hooks／symlink 前必看的工具層踩坑
4. 協作慣例（語言、commit、換窗、派工）→ `rules/COLLABORATION_PROTOCOLS.md`

## 硬規則

- **遵循 `rules/COLLABORATION_PROTOCOLS.md` 全部協定**（不自動 commit、結論先行、英文短語補中文…）。本檔不重複其內容——單一資料源，改協定改那裡。
- **異動分級照 MAINTENANCE §一執行**：🔴 項（`bootstrap.sh` 佈署邏輯、全域個人層 `_global.md` §0 路由表、settings 的 hooks／permissions 結構）未經使用者當次明確授權不碰。
- **一個規則只住一個檔**：發現內容需要出現在兩處時，一處寫全文、另一處寫指標。雙源是這套制度的頭號敵人。
- **不要在本 repo 開 git worktree**：佈署 symlink 以絕對路徑指向主 checkout，worktree 上的修改不會生效（詳 `KNOWN_ISSUES.md` §3）。例外：以 `hooks/`、`tests/`、`tools/` 為主的工作要在 worktree 做，三支測試全過才合回（做法見 `KNOWN_ISSUES.md` §4「hook 腳本有語法錯誤」條）。
- **分支看大小分流**：🟢 單檔小修（錯字、追加一條踩坑、更新路徑）直接 commit 到 master；🟡 改判準、動到多個檔、或是一整批工作（例：公開化的一個批次），先在主 checkout 開 `feature/<主題>` 分支，做完開 PR 合回 master。拿不準就開分支。
  - 這條只管「走 master 還是走分支」。**誰執行 git**（開分支、commit、push、開 PR）與**何時 commit**：預設由使用者執行，AI 改完停在 staging 之前（`rules/MAINTENANCE_AND_LETTER.md` §一-4、`rules/COLLABORATION_PROTOCOLS.md` §1 規則 1）；個人層寫明覆寫才由 AI 代跑。
  - ⚠️ 分支切出來的那段時間，所有 session 讀到的都是這個分支的內容（symlink 指向主 checkout 的路徑，不認分支）。開分支前先確認同一個 repo 有沒有別的窗開著（`ListAgents`），有就先告訴使用者；做完儘快合回、切回 master。改 `hooks/` 不要用這種分支：分支上的 hook 半成品會立即生效，改走上方「不要在本 repo 開 git worktree」那條的例外。
- **讀者是較弱模型**：寫進制度檔的規則要具體、可執行、有判準與正反例；「保持高品質」這類抽象句等於沒寫。查不到的事標註「查不到」，寧可留白不可填錯。
- **核心檔寫作加嚴**：新寫或改寫的內容不標日期（變更紀錄表除外）、不寫私人路徑、不提私人 repo 名（全文 `rules/CODING_STYLE.md` §6-1）。
- **收尾固定動作**：條列本次異動的檔案清單＋一句話原因，提醒使用者 commit（不代跑 git；個人層覆寫了就照覆寫的流程做）。

## 新任務先交需求卡

規則全文只住 `hooks/task-card.md`（由全域 hook 注入，設計見 `hooks/README.md` §6）；改規則改那裡。

## 快速對照

| 我想… | 去哪 |
| --- | --- |
| 加一條踩坑教訓 | 判斷歸屬：工具層→`rules/KNOWN_ISSUES.md`；協作/判斷→`rules/` 對應檔；專案技術事實→該專案的 `project-facts.md` 或 `review-checklist.md`（位置見 `rules/MAINTENANCE_AND_LETTER.md` §一-2）；個人習慣→跨專案的進全域個人層 `_global.md`、單一專案的進專案個人層 `PERSONAL.md`（都改母本，不改 `~/.claude/personal/` 的 symlink） |
| 接入新專案 | `docs/SETUP.md`「接入新專案」節（bootstrap 參數化用法） |
| 產換窗指令 | 格式與硬規則在 `rules/COLLABORATION_PROTOCOLS.md` §3；唯一存放位置＝該專案筆記目錄的 `HANDOFF.md` |
| 知道制度為什麼長這樣 | `rules/MAINTENANCE_AND_LETTER.md` §二（給未來 session 的信） |

@~/.claude/personal/agent-relay-kit.md
