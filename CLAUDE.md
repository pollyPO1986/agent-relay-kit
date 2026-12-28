# CLAUDE.md — agent-relay-kit（工作憲法 repo）

語言硬規則：全程使用正體中文（台灣）回覆；若你正用英文，立即切回。

## 這個 repo 是什麼

可攜的工作憲法：把高階模型的判斷力外化成制度檔，讓不同層級的模型在同一個框架下穩定自主產出。
三層結構：`rules/`＝跨專案通用制度、全域個人層 `~/.claude/personal/_global.md`（語言、偏好、制度路由表；掛進 `~/.claude/CLAUDE.md`）、專案個人層 `~/.claude/personal/<專案>.md`（PERSONAL.md、個人 settings 等）。個人層**不住本 repo**：有自己的個人層母本目錄（見 `docs/SETUP.md`「個人層母本目錄」）就由 `bootstrap.sh` 以 symlink 佈署，沒有就自 `templates/` 複製真檔。
（知識歸位拆分後，專案技術事實已入各專案 repo 版控（專案 root `CLAUDE.md` 與專案 docs）；本 repo 只留憲法。）

⚠️ **先確認這份是不是「線上生效」的**：跑 `readlink ~/.claude/agent-relay-rules`。

- 指向**別的資料夾**（生效副本）：這份是開發副本，改檔、切分支、開 worktree 都不影響其他 session；合併、發版、生效副本切到新 tag 之後才生效。**不要順著 symlink 去改生效副本的檔**——改制度檔一律改這份。做法全文見 `docs/SETUP.md`「維護者：生效副本與開發副本分開」。
- 指向**這份的 `rules/`**，而且 `git branch --show-current` 沒有輸出（detached HEAD＝停在 tag）：**你在生效副本裡**，這份不改檔、不開分支，改制度檔去開發副本（`docs/SETUP.md`「維護者：生效副本與開發副本分開」）。
- 指向**這份的 `rules/`**，而且在分支上（`git branch --show-current` 有輸出）：沒分開，這份就是線上內容，你的每個 Edit 立即影響所有 session；照 `rules/KNOWN_ISSUES.md` §3「agent-relay-kit 本身不要開 git worktree」條的限制做事。

三種情況都要先確認自己有權限動（見下方異動分級）。

## 開工前必讀（依序）

1. `README.md` — 總覽；結構與名詞見 `docs/CONCEPTS.md`，佈署模型與新機建置見 `docs/SETUP.md`
2. `rules/MAINTENANCE_AND_LETTER.md` §一 — 異動分級（🟢 可自改／🟡 先提案／🔴 不碰），**決定你這次能不能動手**
3. `rules/KNOWN_ISSUES.md` — 動 settings／hooks／symlink 前必看的工具層踩坑
4. 協作慣例（語言、commit、換窗、派工）→ `rules/COLLABORATION_PROTOCOLS.md`

## 硬規則

- **遵循 `rules/COLLABORATION_PROTOCOLS.md` 全部協定**（不自動 commit、結論先行、英文短語補中文…）。本檔不重複其內容——單一資料源，改協定改那裡。
- **異動分級照 MAINTENANCE §一執行**：🔴 項（`bootstrap.sh` 程式邏輯，只改註解或印出的文字不算、全域個人層 `_global.md` §0 路由表、settings 的 hooks／permissions 結構）未經使用者當次明確授權不碰。
- **一個規則只住一個檔**：發現內容需要出現在兩處時，一處寫全文、另一處寫指標。雙源是這套制度的頭號敵人。
- **worktree 看副本分不分開**：分開了（上方 `readlink` 指向別處）＝可以開 worktree，改 `hooks/` 一樣要三支測試全過才開 PR；沒分開＝不要在本 repo 開 worktree，例外與做法見 `KNOWN_ISSUES.md` §3「agent-relay-kit 本身不要開 git worktree」條與 §4「hook 腳本有語法錯誤」條。
- **分支看大小分流**：🟢 單檔小修（錯字、追加一條踩坑、更新路徑）直接 commit 到 master；🟡 改判準、動到多個檔、或是一整批工作（例：公開化的一個批次），先在主 checkout 開 `feature/<主題>` 分支，做完開 PR 合回 master。拿不準就開分支。
  - 這條只管「走 master 還是走分支」。**誰執行 git**（開分支、commit、push、開 PR）與**何時 commit**：預設由使用者執行，AI 改完停在 staging 之前（`rules/MAINTENANCE_AND_LETTER.md` §一-4、`rules/COLLABORATION_PROTOCOLS.md` §1 規則 1）；個人層寫明覆寫才由 AI 代跑。
  - ⚠️ 副本沒分開時，分支切出來的那段時間，所有 session 讀到的都是這個分支的內容（symlink 不認分支）。開分支前先確認同一個 repo 有沒有別的窗開著（`ListAgents`），有就先告訴使用者；做完儘快合回、切回 master。改 `hooks/` 不要用這種分支，改走上方 worktree 那條。副本分開了就沒有這個問題，但同一份開發副本有別的窗開著時，切分支仍會換掉對方工作樹裡的檔，照樣先 `ListAgents` 確認。
- **讀者是誰**：主對話多半是 Opus，也可能是 Sonnet 或 Haiku；subagent 是 Sonnet、Haiku。寫進制度檔的規則照下面五點：
  - **寫判準與理由**：什麼情況適用、為什麼。讀者知道理由，碰到沒寫到的情況才判斷得出來。「保持高品質」這類抽象句等於沒寫。
  - **例子只在兩種情況附**：改寫自真實事故，或光看判準會誤解。例子寫在它說明的那條規則旁邊，不另開「示範」節，同一個例子不寫第二處。
  - **規則不藏在例子裡**：例子只示範條文已經寫明的事。例子裡出現條文沒有的做法，就把它寫成條文。
  - **加重語氣不能代替理由**：「務必」「不可跳步」「一個都不能省」不會提高遵守率。同一件事不寫第二次，要提醒就放指標。
  - **動筆前先問兩件事**：這條能不能改成機械檢查（hook、permissions、測試）？失誤發生的當下，這條會不會在 context 裡？不會就放常駐層或 hook，不放按需讀取的檔。
  - 查不到的事標註「查不到」，寧可留白不可填錯。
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
