---
name: setup
description: 接入專案的問答入口（Setup）——第一次在這台機器用時問回覆語言（寫全域個人層 _global.md），每個專案第一次用時問筆記 profile（從 ~/.claude/skills/notes-* 列選）、筆記位置、進不進版控（profile 與版控寫專案個人層，筆記位置寫這台電腦的本機設定檔），然後建 HANDOFF.md，再照所選 profile 的骨架範本建其餘檔。舊設定 setup:mode= 會提議轉成 profile。已設定過再打不重問：筆記目錄或 HANDOFF.md 不存在就照設定補建，再回報現況。使用者跑完 bootstrap.sh 後、或在新專案第一次開 session 時打 /setup。
---

# /setup — 接入專案（Setup，問答＋寫個人層＋建筆記骨架）

> **這份 skill 是什麼**：所有「要問使用者才知道」的接入題集中在這裡問一次；`/ko` 之後永遠不問。
> 母本在 `agent-relay-kit/skills/setup/`（symlink 佈署到 `~/.claude/skills/setup`）。
> **它寫什麼**：①`~/.claude/personal/_global.md` 的語言 ②`~/.claude/personal/<專案名>.md` 的
> `setup:notes_profile`／`setup:notes_vcs` 兩行＋§5 外部筆記條目 ③本機設定檔的 `notes_dir.<專案名>`（筆記位置；每台電腦各一份、放在工具包旁邊、不進版控，說明見工具包 `templates/agent-relay-kit.local.template`）④筆記目錄、`HANDOFF.md`，以及所選 profile 列的骨架。
> **機器路徑不寫進個人層**：個人層常在多台電腦間共用（同一個 repo），寫進去的路徑在另一台會指到不存在的地方。
> **`<本 skill 目錄>`**：下文指令裡的這個字樣，換成載入本 skill 時給的 base directory。
> **它不寫什麼**：專案 repo 的任何檔（含 root `CLAUDE.md` 的 import 行——那是入版控的，請使用者自己加）；
> profile 的骨架內容（照該 profile skill 的「骨架範本」節，不在這裡重寫）。
> **問答工具**：用 `AskUserQuestion`。若本 session 內它不可用，把題目與選項列在回覆裡、停下等文字回答，不要自己選。

## 第 0 步：開場與定位（還沒知道語言，第一句中英雙語）

- 第一句固定：「/setup：接入專案設定。Setting up this project; I will ask a few questions first.」
- 定位專案名：讀專案 root `CLAUDE.md` 末行 `@~/.claude/personal/<專案名>.md`，取 `<專案名>`。
  - **沒有這行→停**，回覆：「專案 CLAUDE.md 末行需要加 `@~/.claude/personal/<專案名>.md`（入版控、同事機器沒這檔會靜默略過）。加好後再打 /setup。」`<專案名>` 用 repo 目錄名建議。不代改專案 repo。
- 主 checkout 路徑：`git worktree list` 的**第一行**（不要用 cwd 推算，你可能在 worktree 裡）。

## 第 1 步：全域題（每台機器一次）

Read `~/.claude/personal/_global.md`：

- 檔不存在→停，回覆「請先在 agent-relay-kit 跑 `./bootstrap.sh <專案名> <主 repo 路徑>`」（本 skill 所有「重跑 bootstrap」都指：副本分開時在生效副本跑，見 agent-relay-kit `docs/SETUP.md`「維護者：生效副本與開發副本分開」）。
- 含 `setup:language=TODO` 行（檔頂「機器可讀設定」區塊內的純文字行）→問一題（AskUserQuestion）：
  - **回覆語言**：正體中文（台灣）／English／其他（Other 填語言名）。無預設。
- 寫入（Edit；個人層是 symlink 時照下方「個人層是 symlink 時怎麼寫」做）：
  - `setup:language=TODO`（檔頂「機器可讀設定」區塊內的純文字行） → `setup:language=<代碼，如 zh-TW／en>`
  - 「語言硬規則」節那行 → 用所選語言寫一句硬規則（正體中文＝「全程使用正體中文（台灣）回覆；若你正用英文，立即切回。」；English＝「Reply in English throughout.」；其他照樣式寫）。
- 語言已填→跳過本步，之後都用它回覆。
- 檔內若還有舊的 `setup:default_mode=` 行：**不動它**，在第 4 步回報裡加一行「全域層有已停用的 `setup:default_mode` 行，可手動刪除」。

## 第 2 步：專案題（每專案一次）

Read `~/.claude/personal/<專案名>.md`：

- 檔不存在→停，回覆同第 1 步的 bootstrap 提示。
- **舊設定相容**：有 `setup:mode=` 行、沒有 `setup:notes_profile=` 行→只問一題（AskUserQuestion），使用者同意才改，不自動改：
  - 對應：`lite`→`notes-lite`；`full`→`notes-topics`（說明「舊 full 結構最接近的完整架構；只改設定行，不搬動舊檔」）；`inherit`→`notes-lite`。
  - 選項：①照上面對應改（Recommended）②改選其他 profile（再列下方 profile 選單）③先不改（第 4 步回報標「未轉換」）。
  - 改法：把 `setup:mode=...` 那行**換成** `setup:notes_profile=<名>`（同一行位置，不保留舊行）。不動其他設定行。
  - **選的是照對應表的 profile（選項①）**→不動筆記目錄任何檔，接著做下方「查這台的筆記路徑」。
  - **選了別的 profile（選項②，例 lite 改選 notes-topics）**→再問一題：「要不要照 `<新 profile>` 的骨架範本補建缺少的檔？已存在的檔不覆蓋、不搬動、不改內容」（①補建（Recommended）②先不建，第 4 步回報標「骨架未建」）。
    - 選補建→照第 3 步第 5 點建檔，逐檔先 `ls` 判斷，**已存在就略過並記下檔名**。`HANDOFF.md` 一律不動：它的戳記與「待辦」段如果跟新 profile 不合，只在第 4 步回報裡列出差異（例：「HANDOFF 仍有待辦段，notes-topics 的待辦住 PRODUCT_BACKLOG，請手動搬」），不代搬。
    - 補建只是建空骨架，**不是遷移**：舊筆記內容要不要搬進新結構，是另一件事，要使用者拍板。
    - 補建題答完（或選先不建）→接著做下方「查這台的筆記路徑」。
- **查這台的筆記路徑**（本機設定檔；照抄執行）：

  ```bash
  bash <本 skill 目錄>/../../tools/machine-paths.sh get notes_dir.<專案名>
  ```

  結果記成「筆記路徑狀態」，只會是下面三種之一：
  - **已填**：印出一個路徑，而且那個目錄在這台存在。
  - **失效**：印出一個路徑，但目錄在這台不存在。多半是換電腦時整個資料夾帶過來，本機設定檔裡還是舊電腦的路徑。
  - **未填**：沒有輸出（exit 1）。這時再看個人層有沒有舊版留下的 `setup:notes_dir=` 行：
    - 有，而且那個路徑在這台存在→照第 3 步第 2 點寫進本機設定檔（搬家，不用問），狀態改算「已填」；第 4 步回報寫明「已從個人層搬到本機設定檔」。
    - 有，但路徑在這台不存在→算「失效」。
    - 沒有→維持「未填」。
  - 個人層舊的 `setup:notes_dir` 行**不刪、不改**：個人層常是多台共用的 repo，另一台可能還沒跑過新版 `/setup`。第 4 步回報提醒使用者，每台都跑過之後再自己刪。
- **缺什麼問什麼**（題目見下方「三題」；一次問完；三題都不缺就不問）：
  - 筆記路徑狀態是「未填」或「失效」→問第 2 題（筆記位置）。「失效」時在題目裡附上舊路徑，說明它在這台不存在；個人層舊的 `setup:notes_dir` 行指向的目錄在這台存在的話，把它列為第一個選項（Recommended，理由：裡面已經有筆記），免得建出空白筆記、漏掉原本那份。
  - `setup:notes_profile` 缺或是 `TODO`→問第 1 題。筆記路徑原本就「已填」、而且所選 profile 的骨架不只 HANDOFF 時，接著問上面「舊設定相容」的補建題（規則相同：已存在不覆蓋、HANDOFF 不動）。
  - `setup:notes_vcs` 缺或是 `TODO`→問第 3 題。
  - 問完照第 3 步寫檔；沒有要問的題就直接做下方「設定已填時補建」，再到第 4 步。
- **設定已填時補建**：設定已填，不代表這台機器上真的有筆記（換新電腦、筆記目錄被搬走或刪掉）。所以不問題目，照已填的設定逐項檢查，缺的補、在的不動：
  1. 筆記目錄不存在→照第 3 步第 3 點建（`setup:notes_vcs=yes` 才 `git init`；位置落在別的 repo 工作樹內照樣先告知）。
  2. `<notes_dir>/HANDOFF.md` 不存在→照第 3 步第 4 點建骨架。已存在就不動。
  3. 所選 profile 的骨架不只 HANDOFF 時，缺的檔照第 3 步第 5 點補建，已存在的略過；骨架裡要使用者拍板的題照該 profile 的步驟問。
  4. 第 4 步回報的 `HANDOFF.md`、profile 骨架兩行寫明這次補建了什麼。都在＝寫「已存在略過」。
- **三題**：
  1. **筆記 profile**：Bash `ls -d ~/.claude/skills/notes-*/` 列出所有 profile，逐支 Read `SKILL.md` frontmatter 的 `description`，用它當選項說明。
     - `notes-lite` 標 Recommended，排第一。
     - 超過 4 支時：列 notes-lite、notes-topics 與另一支，其餘請使用者用 Other 填 skill 名。
     - 一支都掃不到→停，回覆「`~/.claude/skills/` 沒有 `notes-*` profile，請在 agent-relay-kit 重跑 `./bootstrap.sh`」。
  2. **筆記位置**（判準與代價的權威＝`rules/NOTES_ARCHITECTURE.md` §2-1）：①與主 checkout 同層 `<主 checkout 的上一層>/<專案名>-note/`（預設）②專案根目錄內 `<主 checkout>/<專案名>-note/`（明講代價：worktree 看不到、專案工具可能掃到）③自訂上層目錄（Other 填絕對路徑）：使用者填的是**上層目錄**，筆記目錄＝`<填的路徑>/<專案名>-note/`，一律在底下多建這一層，不要直接用填的路徑當筆記目錄（多個專案共用同一個上層時才不會混在一起）。例：填 `<home>/notes` → 筆記目錄＝`<home>/notes/<專案名>-note`。填的路徑末段已經是 `<專案名>-note` 時不重複加。
  3. **進不進版控**：否（預設）／是（筆記目錄自己 `git init` 成獨立 repo，不掛進專案 repo）。
- 使用者沒明確回答就用預設值，不追問第二次。

## 第 3 步：寫檔（依序；任何一步失敗→列「已完成／未完成」清單、不回滾、停下）

1. 專案個人層（Edit；這次有問到的才寫）：`setup:notes_profile`、`setup:notes_vcs` 兩行；§5「外部筆記」條目寫人讀版（profile＋是否進版控；路徑寫「見本機設定檔」，不寫實際路徑）；§0「主 repo 絕對路徑」填主 checkout。**不寫 `setup:notes_dir`**。個人層是 symlink 時照下方「個人層是 symlink 時怎麼寫」做。
2. 本機設定檔（筆記路徑有問到或要搬家時才寫）：照抄執行，`<筆記目錄>` 寫絕對路徑：

   ```bash
   bash <本 skill 目錄>/../../tools/machine-paths.sh set notes_dir.<專案名> <筆記目錄>
   ```

   印出「已寫入 <本機設定檔路徑>：…」才算成功（檔案不存在時腳本會先從模板建）；接著用上面 `get` 那行讀回，跟寫入的值一致才往下。exit 2＝鍵或值格式不對，照錯誤訊息停下回報，不改用 Edit 直接寫本機設定檔。
3. 筆記目錄：`mkdir -p <notes_dir>`。若路徑落在**另一個 git repo 的工作樹內**（`git -C <notes_dir> rev-parse --show-toplevel` 有結果且不是筆記目錄本身）→先告知再建；選②且不進版控→把目錄名寫進專案 `.git/info/exclude`（**不要改 `.gitignore`**）。選「進版控」→在筆記目錄 `git init`。
4. `HANDOFF.md`：**已存在不覆蓋**（印「已存在，略過」）。不存在→照範本 `templates/HANDOFF.template.md` 建骨架（路徑：`<本 skill 目錄>/../../templates/HANDOFF.template.md`；硬規則見 `rules/COLLABORATION_PROTOCOLS.md` §3）：戳記 `session=<git branch --show-current> at=<現在 ISO 時間> profile=<所選 profile>`；人工段四小節先放「（待填）」；「待辦」段留不留照所選 profile 契約第 5 欄；自動快照段留空。
5. Read 所選 profile 的 `SKILL.md`，照它的「骨架範本」節建其餘檔（**已存在的檔不覆蓋**）；該節要使用者拍板的（例如 Phase 劃分），照它的步驟問。profile 骨架只有 HANDOFF（如 notes-lite）＝到此為止。

### 個人層是 symlink 時怎麼寫（第 1、2、3 步寫個人層都適用）

個人層用母本目錄佈署時，`~/.claude/personal/` 底下的檔是 symlink，Edit 工具拒寫 symlink（`rules/KNOWN_ISSUES.md` §3）。寫之前先查：

```bash
f="$HOME/.claude/personal/<檔名>.md"
if [ ! -L "$f" ]; then echo "不是 symlink"
elif [ ! -e "$f" ]; then echo "死連結：$(readlink "$f")"
else t="$f"; while [ -L "$t" ]; do n="$(readlink "$t")"; case "$n" in /*) t="$n" ;; *) t="$(dirname "$t")/$n" ;; esac; done; echo "$t"
fi
```

輸出只會是下面三種之一（不用 `readlink -f`：舊版 macOS 不一定支援，而且它遇到死連結也會印路徑）：

- 印「不是 symlink」＝真檔，照原本的路徑 Edit。
- 印「死連結：<路徑>」＝停，回報「個人層連結指向不存在的檔 <路徑>，請在 agent-relay-kit 重跑 `./bootstrap.sh`」。
- 印出一個路徑＝母本（連結指向連結時已解析到最後一層）。**對這個母本路徑 Edit**（內容與改法完全相同），流程照常往下走，不停下。母本住在別的 repo，寫母本仍是 `/setup` 本來就該寫的個人層，不算越界；但 git 不歸 `/setup` 管：不 add、不 commit，第 4 步回報寫明「寫入的是母本 <路徑>」並提醒使用者到母本 repo commit。
- ❌ 不要把 symlink 換成真檔、不要用 Bash 的 `sed -i`／重導向繞過 Edit：前者讓之後改母本不再生效，後者不留可檢查的改動。

## 第 4 步：回報（每次 /setup 結尾固定）

```markdown
## /setup 現況
- 全域層 `~/.claude/personal/_global.md`：語言＝<值>（<本次寫入／原已設定>）
- 專案層 `~/.claude/personal/<專案名>.md`：profile＝<值>、進版控＝<是/否>（<本次寫入／原已設定／舊設定已轉換／未轉換>）
- 本機設定檔 `<machine-paths.sh path 印出的路徑>`：筆記＝<絕對路徑>（<本次寫入／原已設定／已從個人層搬入／舊路徑在這台不存在、已重填>）
- 個人層舊行：<個人層還有 `setup:notes_dir` 行才寫：「個人層的 `setup:notes_dir` 行已不使用；每台電腦都跑過 `/setup` 之後，請到個人層（母本）刪掉這一行」；沒有就省略這行>
- 寫入位置：<個人層是真檔＝寫「直接寫入」；是 symlink＝寫「寫入的是母本 <路徑>，請到個人層母本 repo commit」（全域層、專案層各寫一行）；本次沒寫個人層＝省略這行>
- `HANDOFF.md`：<本次建立／已存在略過／未建（原因）>
- profile 骨架：<本次建立的檔清單／已存在略過的檔清單／只有 HANDOFF／骨架未建>
- 舊筆記與新 profile 的差異：<轉換時選了別的 profile 才寫，例如 HANDOFF 待辦段要手動搬；沒有就寫「無」>
- 下一步：打 `/ko` 開工（骨架若有未完成的拍板題，先完成）
```
