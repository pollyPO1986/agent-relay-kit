# LOCAL_TOOLBOX — 本機環境工具白名單與使用紀律（通用層）

> **這份檔案是什麼**：Agent 在本機可以用哪些 CLI 工具、缺工具時怎麼辦的權威清單。
> 跨專案適用；專案內套件（進 package.json）的安裝紀律另見 `COLLABORATION_PROTOCOLS.md` §6。
> 白名單會隨多專案維運持續成長——新增一律由使用者拍板（§4 維護）。

## 1. 三段式使用規則

1. **白名單內（§3）**：直接用，不必探測、不必問。
2. **本機已有、但未登記**：可以用，但**回報中必須註明**「本次用了未登記工具 X（用途）」——使用者認為值得推廣就補進白名單。
3. **本機沒有**：一律停下來問，**嚴禁自行安裝**。提案格式：工具名＋用途＋為什麼白名單現有工具不夠＋建議安裝方式，由使用者拍板並親自安裝。

## 2. 硬禁令與慣例

- **禁止任何持久化安裝**：`brew install`、`npm install -g`、`pip`／`pip3 install`、`uv tool install`、`cargo install`、`gem install`、`curl ... | sh` 類安裝腳本——全部走 §1 第 3 條提案流程。歷史教訓：曾有 Agent 為找檔案擅裝全域 Python 3，與使用者的 uv 管理習慣衝突。
  - 輔助網：使用者層 `~/.claude/settings.json` `permissions.ask` 已攔上述安裝指令前綴（10 條）。⚠️ 與 git commit 攔截同限制——比對的是指令文字，換個寫法就漏；`curl | sh` 類安裝腳本不在清單裡、本來就攔不到，**第一道防線是本檔禁令本身**（行為全文見 `KNOWN_ISSUES.md` §1）。
- **Python 一律走 uv 生態**：`uv run`／`uvx`；**禁止裸呼叫 `python3`、禁止 pip**——機器上有系統內建的 `python3`，但它不是給 Agent 用的入口。
  - ⚠️ **「裸呼叫」含臨時一行式**：`python3 -c "import json; ..."` 解析 JSON 也算違規——這是實際高頻失效樣態（模型不覺得這是「工具選擇」問題）。臨時 JSON 解析一律用白名單的 `jq`；真需要 Python 才 `uv run`。
  - 輔助網：使用者層 PreToolUse hook（`hooks/bash-guard.sh`）會 deny 指令起始位置的 `python`／`python3` token（攔得到複合指令；grep 內容、檔名含 python 不誤傷）。第一道防線仍是本禁令。
- **npx 臨時執行僅限登記慣例**：`npx tsx`；專案特有的 npx 慣例登記在該專案個人層。其他 npx 套件＝下載並執行任意程式碼，比照「本機沒有」走提案流程。
- **指令字串裡不放機密值**：需要 token／密碼／API key 的指令，值一律經環境變數（`$VAR`／`${VAR}`）、`.env` 或工具自己的憑證檔傳入，不寫進指令本身。理由：使用者在權限提示選「Yes, and don't ask again」時，harness 會把規則寫進 `settings.local.json`，指令也會留在 transcript（機制、偵測與外洩處置見 `KNOWN_ISSUES.md` §1「settings 明文機密」）。
  - 判準（指令裡出現下列「實值」就違規；後面接 `$` 變數不算）：`-p<密碼>`（mysql 類）、`://user:pass@`、`sk-…`、`ghp_…`／`github_pat_…`、`AKIA…`、`npm_…`、`xoxb-…`、`Bearer <實值>`、`_authToken=<實值>`。
  - ❌ `curl -H "Authorization: Bearer eyJhbGciOi…" https://api.example.com` ✅ `curl -H "Authorization: Bearer $API_TOKEN" https://api.example.com`
  - ❌ `git clone https://user:p4ss@host/r.git` ✅ 走 credential helper 或 ssh key
  - 使用者貼了帶實值的指令要你跑：先指出、建議改成環境變數，使用者確認後才照跑；回覆裡不複述機密值。
- **寫檔路由**（改檔時依序選，前一級做得到就不往下）：
  1. **單檔修改：內建 Edit／Write**（首選）——有 diff 顯示、走權限審核。
  2. **結構化設定檔（YAML／JSON）：`yq -i`／`jq`**——`jq` 沒有就地寫入，輸出到暫存檔再 `mv` 回原檔：`jq '.a=1' x.json > x.json.tmp && mv x.json.tmp x.json`。`yq` 改 YAML 後空行與縮排是否保留、能否輸出 TOML：未實測，改完用 `git diff` 確認。
  3. **純文字／regex 批次替換（多檔、單行）：`sd`**——只做單行替換；多行替換用第 1 級的 Edit。下面幾條都實測過。
     - **預設逐行比對**：搜尋字串含換行時，不加 `-A`（`--across`）就比對不到，而且結束碼 0、沒有輸出、檔案不變。真的要用 `sd` 跨行才加 `-A`。
     - **預設加 `-F`**（字面字串，不當 regex），真的需要 regex 才拿掉。不加 `-F` 會靜默改壞的兩種情況：①替換字串裡的 `$5`、`$HOME`、`${var}` 被當成擷取群組，變成空字串 ②搜尋字串首尾是 `|`（例：markdown 表格列）時，空的分支會比對到每個空字串，整個檔被塞滿替換字串。
     - 搜尋字串以 `-` 開頭（例：markdown 清單）要在前面加 `--`，否則被當成選項，報錯、結束碼 2。
     - `-F` 模式下 `\n` 是字面兩個字元；要比對換行就在引號裡放真的換行（並加 `-A`）。
     - **改完一定確認有改到**：用 `git diff --stat` 或 `rg -c -F -- '<新字串>' <檔>`。不能看 `-p` 有沒有輸出：沒比對到時，`-p` 也照樣印出整個原檔。
     - 先確認比對得到才替換的寫法：`rg -qF -- '<舊字串>' a.md && sd -F -- '<舊字串>' '<新字串>' a.md`（`rg` 沒比對到時結束碼 1，後面的 `sd` 不會跑）。
     - `-p` 印的是替換後全文（多檔以 `----- FILE <檔名> -----` 分段），不是 diff；檔案多時改在 git 工作樹內直接套用，再用 `git diff` 檢查。
     - 用 regex 時，擷取群組後面緊接字元要寫 `${1}x`；寫 `$1x` 會報 ambiguous 錯誤、不替換。
     - 版本：逐行預設從上游 v1.1.0 起（v1.1.0 的 README 已寫明；CHANGELOG 仍把這項變更 #328 列在 Unreleased），說「預設跨行」的舊文章不適用。`sd -V` 印的版本不準：v1.1.0 標籤的 `Cargo.toml` 還寫 `1.0.0`。要查實裝版本用 `brew info sd`。
     - ✅ `sd -F -p 'http://old.example.com' 'https://new.example.com' a.md b.md`（預覽）→ 拿掉 `-p` 套用 → `git diff --stat` 確認
  4. **程式碼結構重構（TS／JS）：`ast-grep`**——不加 `-U` 只印 diff（＝預覽），確認後加 `-U` 套用。指令寫全名 `ast-grep`，不用別名 `sg`（Linux 上 `sg` 是另一個系統指令）。
     - ✅ `ast-grep run -p 'foo($A, $B)' -r 'bar($B, $A)' -l ts src/`
     - ⚠️ `.vue` 單檔元件預設掃不到（`-l ts`／`-l html` 對 `.vue` 皆零命中）；要支援需另設 ast-grep 專案設定，未實測。Vue 檔改用 Edit。
- **禁止的改檔方式**：
  - `sed -i`：**完全禁止**（GNU／BSD 寫法都算）。sed 只用於唯讀輸出，如 `sed -n '10,20p' x.md`。
  - `perl -pi`、`node -e` 一行式改檔：禁止，改走上面的寫檔路由。
  - 讀寫同一檔的重導向：shell 先清空目標檔才執行指令，結果是空檔。❌ `jq '.a=1' x.json > x.json` ✅ 寫暫存檔再 `mv`（見寫檔路由第 2 級）。
  - Python 一行式改檔：已由上方 Python 條禁止，不另立。
  - 輔助網：同一支 PreToolUse hook（`hooks/bash-guard.sh`）會 deny `sed -i`、`perl -i`（含複合指令、`xargs`、`find -exec`、`bash -c`）；`node -e`、讀寫同一檔的重導向攔不到。已知誤擋與漏擋見 `hooks/README.md` §8。第一道防線仍是本禁令。
- macOS 內建 POSIX 工具（sed／awk／grep／find…）與 zsh 內建不受本檔限制，直接用；例外＝上方「禁止的改檔方式」（`sed -i` 等）。zsh 跟 bash 不同、又不報錯的寫法見 §2-1。

### 2-1. Bash 工具的 shell 不一定是 bash

- **事實**：Bash 工具跑的是使用者的登入 shell。官方 env-vars 文件 `CLAUDE_CODE_SHELL` 條：「Auto-detection uses your `$SHELL` when it points to `bash` or `zsh`」。作者機器上是 zsh 5.9。查自己的機器：`echo "zsh=$ZSH_VERSION bash=$BASH_VERSION"`。臨時指令照這個 shell 的行為寫；腳本檔有 `#!/bin/bash` 開頭、或用 `bash <檔>` 跑的才是 bash。
- **硬規則**：清單一律放陣列（`arr=(a.md b.md)`，用 `"${arr[@]}"`），或一行一個配 `while IFS= read -r f; do …; done <<< "$list"`。不要靠沒加引號的變數自動拆字。這兩種寫法在 zsh 與 bash 3.2 都能跑。
- **不要一律包 `bash -c`**：macOS 的 `bash` 是內建 3.2（沒有 `mapfile`，`**` 只比一層），而且拿不到 Bash 工具 shell 快照裡的 nvm 與別名。
- **網址、參數裡有 `?`、`*`、`[` 要加引號**：zsh 會當成萬用字元，比對不到就報錯，整條指令不跑（見下表最後一列）。❌ `curl https://api.example.com/x?page=2` ✅ `curl 'https://api.example.com/x?page=2'`
- 對照表：只收「不報錯、結果靜默出錯」的情況，會直接報錯的不收。下表 zsh 那欄都在 zsh 5.9 實測過。

| 寫法 | bash | zsh（靜默出錯） | 兩邊都對的寫法 |
| --- | --- | --- | --- |
| `files="a.md b.md"; for f in $files` | 拆成 2 個 | 只跑 1 次，`$f` 是整串；`rg x $files`、`shellcheck $files` 也把整串當成一個檔名 | 陣列配 `"${arr[@]}"`，或 `while IFS= read -r` |
| `[[ $x =~ (re) ]]` 後讀 `${BASH_REMATCH[1]}` | 擷取結果 | 空的（結果在 `$match`） | `printf '%s' "$x" \| rg -o '<re>'`，或寫成 bash 腳本檔 |
| 管線後讀 `${PIPESTATUS[@]}` | 各段結束碼 | 空的（在 `$pipestatus`） | `set -o pipefail` 後看 `$?`（任一段失敗就非 0，兩邊都支援） |
| `echo "$s"`（`$s` 含 `\t`、`\n`） | 原樣印出 | 把反斜線解譯成 tab、換行，含跳脫字元的 JSON 被改壞 | `printf '%s\n' "$s"` |
| `${arr[1]}` | 第 2 個元素（從 0 起算） | 第 1 個元素（從 1 起算） | `"${arr[@]}"` 整批處理，不寫死索引 |
| `ls *.zzz; echo next`（沒有符合的檔） | 字串原樣保留，`echo next` 照跑 | 報 `no matches found`，同一行後面的指令全部不跑 | 先用 `find . -name '*.zzz'` 確認，或把萬用字元加引號交給工具處理 |

## 3. 白名單（實機盤點）

> 本表是作者機器的實機盤點，當**範例**看。用在自己的機器時，先跑 §4 的唯讀盤點指令，把本表改成自己機器上真的有的工具；§1、§2 的使用紀律不用改。

| 工具 | 來源位置 | 用途說明 |
| --- | --- | --- |
| `rg`（ripgrep） | brew（`/opt/homebrew/bin`） | 全文搜尋首選（快、預設尊重 .gitignore） |
| `jq` | macOS 內建（`/usr/bin`） | JSON 查詢與轉換 |
| `yq` | brew | YAML 查詢與轉換 |
| `dyff` | brew | YAML 結構化 diff（k8s manifest 比對） |
| `sd` | brew | 純文字／regex 批次替換，只做單行（§2 寫檔路由第 3 級；預設加 `-F`，改完用 `git diff --stat` 確認） |
| `ast-grep` | brew | 依語法樹搜尋與改寫 TS／JS（§2 寫檔路由第 4 級；不加 `-U` 只預覽；`.vue` 預設不支援） |
| `tree` | brew | 目錄樹輸出（文件／筆記用） |
| `curl` | macOS 內建 | HTTP 請求、BFF endpoint 驗證 |
| `wget` | brew | 檔案下載 |
| `git` | macOS 內建（Xcode CLT） | 版本控制（commit 紀律依 `COLLABORATION_PROTOCOLS.md` §1：時機預設不主動 commit，個人層可覆寫） |
| `gh` | brew | GitHub CLI（PR／issue／API） |
| `nvm`＋node／`npm` | `~/.nvm`（node 版本依各專案 `project-facts.md`，本檔不寫死數字） | 每個 node 類指令前置 `nvm use <版本>` |
| `tsx` | npm 全域（裝在該專案 nvm node 版本內） | TS 腳本直接執行 |
| `docker`／`docker-compose` | docker-desktop（`/usr/local/bin`） | 容器操作（如匯出舊系統資料、本機快取服務） |
| `sqlite3` | macOS 內建 | 輕量 DB 查驗 |
| `uv`／`uvx` | brew | **Python 唯一入口**（§2 慣例；`uv run` 跑腳本、`uvx` 跑一次性工具） |
| `kubectl` | docker-desktop（`/usr/local/bin`） | **限唯讀查詢**（`get`／`describe`／`logs`／`top`）；異動類（`apply`／`delete`／`edit`／`scale`／`rollout`…）一律先問 |

## 4. 維護

- 新增／剔除一律使用者拍板；Agent 只能透過 §1 第 2 條的「回報註明」推薦候選。
- 唯讀盤點類指令（`brew leaves` 等）的 allow 清單：使用者在權限提示中選「don't ask again」逐次累積即可，**不預先批次加 allow**（理由：Agent 呼叫頻率低，不值得預建清單）；實務上太頻繁再回頭批次處理。
- 白名單重生盤點指令（唯讀）：`brew leaves`、`brew list --cask`、`npm ls -g --depth=0`（前置 nvm）、`uv tool list`、`ls /usr/local/bin ~/.local/bin`。
- 修改紀錄收檔尾變更紀錄表（判準見 `CODING_STYLE.md` §6），不散落正文。

## 變更紀錄

| 日期 | 變更 |
| --- | --- |
| 2026-07-14 | 初版（緣起：歷史擅裝全域 Python 3 事件＋工具使用規範討論定案）：三段式規則（姿態 C）＋持久化安裝硬禁令＋Python/uv 慣例＋npx 登記慣例（tsx／skilld 重生成）＋白名單 15 項（實機盤點：brew leaves 8、npm 全域 tsx、docker 全家桶）；kubectl 限唯讀。 |
| 2026-07-14 | 輔助網上線：使用者層 permissions.ask 加 10 條安裝指令前綴攔截（brew／npm -g／pip／uv／cargo／gem），§2 補限制註記。**新 session 實測攔截生效**（`brew install`／`pip install` 皆跳「Permission rule … requires confirmation」；`brew leaves` 跳的是預設「This command requires approval」＝未誤傷）。 |
| 2026-07-28 | §2 Python 條補「裸呼叫含 `python3 -c` 一行式」判準＋PreToolUse deny hook 輔助網（緣起：當日逐字稿實證主 session 與 subagent 多次用 `python3 -c` 解析 JSON——規則只有文字層、無機械攔截、且模型不將其視為工具選擇問題。hook 比對指令起始位置 token、10 案例實測含複合指令全攔／grep 內容與檔名不誤傷；同步 `user-settings-fragment.json` 鏡像＋`DELEGATION_TEMPLATES.md` 通用前置段工具條款）。 |
| 2026-11-09 | memory 稽核清理：§3 nvm／tsx 列移除寫死的舊 node 版號（專案實際已換版、制度端改指向各專案 project-facts）。 |
| 2026-11-10 | §2 新增「指令字串裡不放機密值」（資安提案 H 段拍板；規則全文住此，機制與偵測住 `KNOWN_ISSUES.md` §1、自動掃描＝`hooks/secret-scan-session.sh`）。 |
| 2026-11-18 | §2 新增「寫檔路由」（Edit／Write → yq／jq → sd → ast-grep）與「禁止的改檔方式」（`sed -i` 完全禁止、`perl -pi`／`node -e` 一行式、讀寫同一檔重導向），POSIX 工具條補 `sed -i` 例外；§3 白名單加 `sd`、`ast-grep`。指令皆於暫存目錄實測；ast-grep 預設不支援 `.vue` 為實測結果。緣起：使用者要求規範寫檔工具、不再用 Python 寫檔；外部建議的 dasel／sponge／MCP Filesystem 評估後不採用（與 yq、Edit 重複）。`sed -i` 機械攔截 hook 另案。 |
| 2026-11-18 | §2 補兩處輔助網：python 攔截 hook 改指向 `hooks/bash-guard.sh`（原 inline command 搬進腳本、行為不變）；「禁止的改檔方式」加 `sed -i`／`perl -i` 攔截說明（設計、測試與已知限制住 `hooks/README.md` §8）。 |
| 2026-11-20 | 指向 `COLLABORATION_PROTOCOLS.md` §1 規則 1 的描述改成「時機預設不主動、個人層可覆寫」（規則 1 改寫連動）。 |
| 2026-11-20 | §3 白名單加註「作者機器的範例，用 §4 盤點指令重生成自己的清單」（公開化 B 段）。 |
| 2026-11-24 | §2「npx 臨時執行」拿掉 `npx skilld`，改成「專案特有的 npx 慣例登記在該專案個人層」。 |
| 2026-11-24 | 內文日期瘦身（CODING_STYLE §6-1）：修改足跡標籤（〔…立／增訂／定〕）刪除；正反例與實證留事件、刪日期；查證錨點留出處與版本號、刪日期；只剩歷史的子句刪除。 |
| 2026-11-24 | 專案權威檔路徑不再寫死 `docs/front-end/rules/`：只寫檔名 `project-facts.md`／`review-checklist.md`，位置規則見 `MAINTENANCE_AND_LETTER.md` §一-2。 |
| 2026-11-30 | 保鮮掃描修正：§2 Python 條的機器狀態改成「系統內建的 `python3`」（原寫的 brew python 已不在）。 |
| 2026-12-07 | 公開化去識別（第 3 批）：正文殘留的作者專案事件、內部名稱與重構用語改成通用說法或標示意（事件教訓不變）；公開前一次性例外：變更紀錄舊列裡的專案名稱與重構用語一併改泛稱（上線後恢復「歷史不回寫」）。 |
| 2026-12-09 | §2 寫檔路由第 3 級 `sd` 改寫：只做單行、預設逐行（跨行要 `-A`，沒比對到時結束碼 0 且不改檔）、預設加 `-F`（不加時 `$5` 變空、表格列塞滿檔案）、`-` 開頭加 `--`、改完用 `git diff --stat`／`rg -c` 確認（`-p` 沒比對到也印原檔）、`rg` 守門寫法、版本坑（v1.1.0 標籤 `Cargo.toml` 仍寫 1.0.0，CHANGELOG 把 #328 列在 Unreleased）；§3 `sd` 列同步。新增 §2-1「Bash 工具的 shell 不一定是 bash」（官方 env-vars `CLAUDE_CODE_SHELL`）：硬規則（清單用陣列或 `while IFS= read -r`）、不一律包 `bash -c`、萬用字元加引號、靜默出錯對照表 6 列。皆於暫存目錄實測（sd 1.1.0、zsh 5.9）。緣起：跨窗派工查證「sd 多行靜默不套用」「zsh 不拆變數清單」兩條踩坑。 |
| 2026-12-10 | §2 安裝禁令輔助網條：舊說法「複合指令攔不到」實測已不成立，改寫並指向 `KNOWN_ISSUES.md` §1 全文；`curl \| sh` 註明本來就不在清單。 |
