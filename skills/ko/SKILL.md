---
name: ko
description: 新 session 開場儀式 KO（Kick-off，啟動／開工；亦即 session orientation 定向）——實讀筆記目錄的 HANDOFF.md 與它指名的檔案，回報開工摘要（現況、下一步、要注意的事）後停下等指示。不問任何問題；找不到個人層或 HANDOFF 就明說缺什麼、建議打 /setup。使用者在接續專案工作的全新 session 打 /ko 時使用；快速問答 session 不適用。
---

# /ko（Kick-off）— 新 session 開場定向

> **這份 skill 是什麼**：取代「手貼長換窗指令」的固定入口。核心設計＝**實讀＋開工摘要**：
> 每個檔案都要用 Read 工具真的讀過，開工前給使用者一份摘要，讓他看得到你接的是哪件事、有什麼要注意。
> **只讀、不問、不建檔**：缺東西就回報缺什麼、建議打 `/setup`、停下。問答與建檔是 `/setup` 的事。
> 母本在 `agent-relay-kit/skills/ko/`（symlink 佈署到 `~/.claude/skills/ko`，跨專案、所有 worktree 生效）。
> 換窗檔格式與硬規則的權威＝`rules/COLLABORATION_PROTOCOLS.md` §3，本檔不重抄。

## 執行步驟（依序、不可跳步）

### 1. 語言自檢

- 語言硬規則住全域個人層 `~/.claude/personal/_global.md`（已由 `~/.claude/CLAUDE.md` import）；照它回覆。若它不在 context（沒跑過 bootstrap）→ 用使用者這則訊息的語言回覆，並在步驟 4 的缺項列出。

### 1-1. 每月用量盤點（只檢查、只提醒，不代跑）

```bash
m="$(cat ~/.claude/state/token-usage.last 2>/dev/null)"; [ "$m" = "$(date +%Y-%m)" ] && echo DONE || echo "PENDING (last=${m:-無})"
```

- `DONE`＝本月已經跑過，回報裡不提。
- `PENDING`＝在回報加一行提醒（格式見步驟 4），**不要自己跑**，使用者說「跑用量盤點」才跑。腳本路徑由 hook 入口反推，不寫死：`"$(cd -P ~/.claude/agent-relay-hooks/.. && pwd)/tools/token-usage.sh"`；跑完腳本會自己寫入本月記號。判讀與回報內容見 agent-relay-kit `rules/MAINTENANCE_AND_LETTER.md` §一-6。
- 這一步不管步驟 2 有沒有缺項都要做。

### 1-2. Claude Code 改版檢查（只檢查、只提醒，不代跑）

Claude Code 改版可能讓規則或 hooks 的行為變了（`rules/KNOWN_ISSUES.md` 有多條綁著版本號），要靠行為評測重測。

```bash
v="$(claude --version 2>/dev/null | awk '{print $1}')"; l="$(cat ~/.claude/state/claude-version.last 2>/dev/null)"
if [ -z "$v" ]; then echo "UNKNOWN"; elif [ "$v" = "$l" ]; then echo SAME; else echo "CHANGED (now=$v last=${l:-無})"; fi
```

- `SAME`＝這個版本已經測過或已決定略過，回報裡不提。`UNKNOWN`＝查不到版本（`claude` 不在 PATH），回報裡不提。
- `CHANGED`＝在回報加一行提醒（格式見步驟 4），**不要自己跑**評測（會花額度）。使用者說「跑行為評測」才跑：在 agent-relay-kit 開發副本或生效副本根目錄跑 `bash tests/behavior/run.sh -n 3`，整個題組跑完腳本會自己寫入記號（只跑部分題目不會寫）。
- 使用者說「這一版略過」：寫入記號 `mkdir -p ~/.claude/state && claude --version | awk '{print $1}' > ~/.claude/state/claude-version.last`，之後同一版不再提醒。
- 記號沒更新就每次開工都提醒，不是只提醒一次。這一步不管步驟 2 有沒有缺項都要做。

### 2. 定位 HANDOFF.md（三跳，任一跳失敗＝停）

1. **專案名**：讀專案 root `CLAUDE.md` 末行的 `@~/.claude/personal/<專案名>.md`，取 `<專案名>`。沒有這行→缺項「專案 CLAUDE.md 未掛個人層」。
2. **筆記目錄**：問本機設定檔（每台電腦各一份、放在工具包旁邊、不進版控；說明見工具包 `templates/agent-relay-kit.local.template`），照抄執行，`<本 skill 目錄>` 換成載入本 skill 時給的 base directory：

   ```bash
   bash <本 skill 目錄>/../../tools/machine-paths.sh get notes_dir.<專案名>
   ```

   印出的一行就是筆記目錄（絕對路徑）。沒有輸出（exit 1）→缺項「本機設定檔沒有這個專案的筆記路徑」，建議打 `/setup`。個人層裡舊的 `setup:notes_dir` 行已不使用，不要拿它代替。
3. **HANDOFF**：`<notes_dir>/HANDOFF.md`。不存在→缺項「HANDOFF.md 不存在」。

硬規則：**不猜路徑、不翻目錄找替代檔、不自己建 HANDOFF**（猜錯會讀到舊筆記或別的專案的筆記，比沒讀更糟）。有任何缺項→跳到步驟 4 的「缺項版」回報，然後停下。

### 3. 實讀（用 Read 工具，禁止憑 context 略過）

1. Read `HANDOFF.md` 全檔。
2. 數人工段行數（Bash）：

   ```bash
   awk '/<!-- handoff:manual:start -->/{f=1;next} /<!-- handoff:manual:end -->/{f=0} f&&NF' <notes_dir>/HANDOFF.md | wc -l
   ```

   HANDOFF 有「待辦」段（`handoff:todo` 標記，例如 notes-lite）時，另數該段的 `- [ ]` 條數；沒有這段就略過。
3. 依人工段「必讀」清單**逐檔 Read**——它列什麼就讀什麼，一個都不能省；讀不到的檔明說路徑與錯誤，不得默默跳過。
4. 「警語」或個人層 §5 若有「ko 例行檢查」項（如 `git fetch origin master` 對時），**當場執行**並把結果納入回報。
5. 檢查 hooks 有沒有生效（Bash，照抄執行；不要憑印象判斷——hook 缺工具時是靜默失效）：

   ```bash
   command -v jq >/dev/null 2>&1 && echo "jq：有" || echo "jq：缺"
   [ -e "$HOME/.claude/agent-relay-hooks/task-card-session.sh" ] && echo "hooks 連結：正常" || echo "hooks 連結：斷了或不存在"
   n="$(grep -c 'agent-relay-hooks/' "$HOME/.claude/settings.json" 2>/dev/null)"; echo "settings 掛的 hook：${n:-0} 處"
   ```

   三行都正常（jq 有、連結正常、hook 至少 1 處）才寫「正常」；任一不正常就照實寫出那一行，提醒使用者處理（缺工具不得自行安裝；連結斷了重跑 `bootstrap.sh`（副本分開時在生效副本跑，見 agent-relay-kit `docs/SETUP.md`「維護者：生效副本與開發副本分開」）；沒掛就合併 `user-settings-fragment.json` 的 `hooks`）。

硬規則：「CLAUDE.md／MEMORY.md 已自動載入」**不能**當作省略實讀的理由——HANDOFF 與必讀檔不在自動 context。

### 4. 開工摘要（開工前回報）

三欄的內容只從 `HANDOFF.md` 取；其他必讀檔只列檔名與更新日期，不摘要內容。

```markdown
## 開工摘要

| 項目 | 內容 |
| --- | --- |
| 現況 | <HANDOFF「現況」的要點> |
| 下一步 | <HANDOFF「下一步」第 1 條原文> |
| 要注意的事 | <HANDOFF「警語」的要點> |

已讀檔案（檔名・更新日期）：

- HANDOFF.md（人工段 N/40 行；待辦 M 條〔有待辦段才寫〕）・<檔頂戳記 at=>
- <必讀 1 的路徑>・<日期或「檔內未標」>

- 人工段 > 40 行或待辦 ≥ 20 條：⚠️ 第一件事提議「照專案 profile（`setup:notes_profile`）的收尾歸檔動作歸檔」或「換 profile」——只提議，不代做。
- ⚠️ ko 例行檢查：<做了什麼、結果；無則寫「無」>
- 🔌 hooks：<正常｜不正常的那一行原文>（步驟 3 第 5 點的指令結果）
- 📊 本月（<YYYY-MM>）尚未跑用量盤點（上次：<記號值或「無」>）；說「跑用量盤點」我就跑〔步驟 1-1 是 PENDING 才寫這行〕
- 🔄 Claude Code 已改版（<now>，上次測過：<last 或「無」>），建議跑一輪行為評測（約 US$3～8）；說「跑行為評測」我就跑，說「這一版略過」我就記下不再提醒。注意：Q05～Q08 讀 Claude Code 的內部紀錄判定子代理行為，改版後若判成「沒有子代理回報」，先查紀錄路徑有沒有變（`tests/behavior/CASES.md`「子代理自己的工具呼叫」條），不要直接當成規則退步〔步驟 1-2 是 CHANGED 才寫這行〕
```

**缺項版**（步驟 2 任一跳失敗時改用這個，然後停下）：

```markdown
## 開工摘要（未完成）

- 語言：<照哪一層的設定回覆；全域個人層不在 context 就寫出來>
- ❌ 缺項：<專案 CLAUDE.md 未掛個人層／本機設定檔沒有這個專案的筆記路徑／HANDOFF.md 不存在>（附你實際查的路徑）
- 建議：打 `/setup` 完成接入；或告訴我正確路徑。
- 📊 用量盤點提醒〔步驟 1-1 是 PENDING 才寫，格式同上〕
- 🔄 改版提醒〔步驟 1-2 是 CHANGED 才寫，格式同上〕
```

### 5. 停下等指示

- 使用者在 `/ko` 後面**有帶任務**：回報完開工摘要接著處理該任務；session 有注入需求卡規則（`hooks/task-card.md`）時，先交需求卡，等使用者回「開始派工」再動手。
- **沒帶任務**：回報完開工摘要停下，等使用者說「開始」或給新任務。不要自作主張開工。
- 缺項版一律停下，即使後面帶了任務。
