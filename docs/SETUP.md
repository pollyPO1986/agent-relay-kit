# SETUP — 安裝、佈署與接入專案

> **這份檔案是什麼**：agent-relay-kit 的完整安裝與佈署說明：佈署模型、個人設定放哪、新電腦從零建置、日常什麼時候跑哪個指令、怎麼接入新專案。
> 只想先看這套制度是什麼、最短怎麼裝，讀 repo 根目錄的 `README.md`；想理解設計與名詞，讀 `docs/CONCEPTS.md`。

## 佈署模型（symlink）

`bootstrap.sh` 建立以下連結（制度母本在本 repo、個人層母本在個人層母本目錄；Claude Code 從專案位置讀）：

| 專案位置（Claude Code 讀這裡）         | → 母本                                                                                                                                           |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| `~/.claude/personal/_global.md`        | `<個人層母本目錄>/_global.md`（全域個人層：語言、偏好、§0 路由表；沒有母本時自 `templates/PERSONAL_GLOBAL.template.md` 複製真檔、已存在不覆蓋） |
| `~/.claude/CLAUDE.md`（追加一行）     | bootstrap 冪等追加 `@~/.claude/personal/_global.md`（檔不存在則建、已有該行跳過、不動其餘內容） |
| `~/.claude/personal/<專案名>.md`       | `<個人層母本目錄>/<專案名>/PERSONAL.md`（專案個人層；由入版控的專案 CLAUDE.md 末行 `@~/.claude/personal/<專案名>.md` import 載入；同事機器沒這檔＝略過、不報錯（本機以 headless session 實測過、實際協作也觀察到；官方文件沒寫）；沒有母本時自 `templates/PERSONAL_PROJECT.template.md` 複製真檔） |
| `<主repo>/.claude/settings.local.json` | `<個人層母本目錄>/<專案名>/settings.local.json`（有才連；含各 worktree）                                                                          |
| `~/.claude/agent-relay-rules`（使用者層） | `rules/`（整夾連結；放使用者層＝所有專案、所有 worktree 讀同一處，不佔專案自己的 `.claude/rules`，也不會在 session 開場自動載入。模型照全域個人層 §0 路由表需要時才讀，讀檔免詢問要靠片段的 Read 允許規則；舊版建在 `<主repo>/.claude/rules` 的連結，重跑 bootstrap 會移除） |
| `<主repo>/.claude/project-rules/*.md`  | 專案個人層剩餘文件（例：自訂筆記、操作備忘，逐檔連結；bootstrap 邏輯＝頂層所有 .md、CLAUDE.md 與 PERSONAL.md 除外）                        |
| `~/.claude/skills/<名>`（使用者層）    | `skills/<名>/`（逐夾連結；**目前有 `ko`、`setup`、`audit-workflow`、`notes-lite`、`notes-topics` 五支工作流核心 skill**；領域 skill（例如前端規範）不住本 repo。放使用者層＝所有專案、所有 worktree 都吃得到）                                      |
| `~/.claude/agent-relay-hooks`（使用者層） | `hooks/`（整夾連結；`~/.claude/settings.json` 的 hook command 一律寫 `"$HOME/.claude/agent-relay-hooks/<腳本>"`，換機器、換 repo 位置都不用改設定） |
| `~/.claude/agents/<名>.md`（使用者層） | `agents/<名>.md`（逐檔連結；目前有 `code-reviewer`。改內容會被熱載入、免重開 session；只有「session 中途才首次建立 `agents/` 資料夾」那次要重開）  |

⚠️ **`<主repo>/CLAUDE.md` 不是 symlink**——三件事別搞混：

- 它與
  `project-facts.md`／`review-checklist.md`／`.claude/settings.json`（團隊設定）都是**真檔、入專案版控**，隨 git 進每個 worktree；要改就直接改專案 repo 的檔。
- 上表的路徑則維持 gitignore（不入專案版控）；版本歷史由母本所在的 repo 承擔。
- **改制度＝改本 repo 的檔；改個人層＝改個人層母本**（Edit 工具拒寫 symlink，AI 編輯時直接指母本路徑）。

**`deploy-target.default`**：個人層母本目錄裡每個 `<專案名>/`
底下一個，內容一行＝該專案主 repo 的路徑。`bootstrap.sh`
不帶路徑參數時先找 `deploy-target.<主機短名>`（`hostname -s`，同一專案在多台機器路徑不同時用它覆蓋、各機一檔），沒有才讀 `.default`；跑腳本時帶路徑可蓋過兩者。

## 維護者：生效副本與開發副本分開

> 只是使用這套工具包、不改它的人跳過本節：你的 clone 就是生效副本，升級照下方「釘住版本」。
> 本節是「生效副本／開發副本」做法的全文；`CLAUDE.md`、`docs/RELEASING.md`、`rules/KNOWN_ISSUES.md` 只寫指標。

**為什麼要分開**：symlink 不認分支、也不管有沒有 commit，直接讀資料夾裡的檔。只有一份 clone 時，在裡面改檔、切分支，每次存檔都立即影響所有專案的 session；hook 寫壞一個字，所有視窗的 Bash 指令甚至訊息都會被擋（`rules/KNOWN_ISSUES.md` §4「hook 腳本有語法錯誤」條）。

**做法：同一個 repo clone 兩份。**

| 副本 | 誰讀它 | 狀態 | 可以做的事 |
| --- | --- | --- | --- |
| 生效副本 | `~/.claude/` 底下的佈署 symlink（bootstrap 從這份跑） | 停在 tag：正式版或 rc（`docs/RELEASING.md` §4），detached HEAD | 只做 `git fetch`、`git checkout <tag>`、跑 `bootstrap.sh`；**不改檔、不開分支** |
| 開發副本 | 只有你和在這份開 session 的模型 | 跟 master 與 `feature/` 分支 | 改檔、開分支或 worktree、跑測試、開 PR |

- **兩份的資料夾名都要是 `agent-relay-kit`**，放在不同的上層目錄（例：開發副本 `~/projects/agent-relay-kit`、生效副本 `~/projects/live/agent-relay-kit`）。原因：片段的 Read 允許規則比對 `//**/agent-relay-kit/rules/**`，資料夾改名就要跟著改規則（`rules/KNOWN_ISSUES.md` §6）。
- **怎麼分辨現在是哪一種**：`readlink ~/.claude/agent-relay-rules`。指向別的資料夾＝已分開，你在開發副本；指向你所在這份、而且 `git branch --show-current` 沒有輸出（detached HEAD，停在 tag）＝已分開，你在生效副本（不改檔）；指向你所在這份、而且在分支上＝沒分開，照 `rules/KNOWN_ISSUES.md` §3「agent-relay-kit 本身不要開 git worktree」條的限制做事。
- **`bootstrap.sh` 一律在生效副本跑**（`cd <生效副本> && ./bootstrap.sh …`；沒分開時就是唯一那份）。bootstrap 把連結接到「它執行所在的那一份」：從開發副本跑，rules、hooks、skills、agents 會全部改指回開發副本、不留備份，分開就被悄悄拆掉了。本檔與其他文件寫的 `<agent-relay-kit 路徑>/bootstrap.sh` 都指這一份。
- **本機設定檔 `agent-relay-kit.local` 放在生效副本旁邊**（例：`~/projects/live/agent-relay-kit.local`）：它記這台電腦的筆記路徑等機器值，位置由實際在跑的那一份工具包往上一層算（`tools/machine-paths.sh`；說明見 `templates/agent-relay-kit.local.template`）。開發副本旁邊不會有這份檔，除非你在開發副本手動呼叫那支腳本。原本只有一份、後來才分成兩份時，舊的那份旁邊的本機設定檔要搬到生效副本旁邊，或在各專案重打一次 `/setup`。
- ❌ 反例：模型要改制度檔時，順著 symlink 找到生效副本的路徑、直接改在那裡——改動立即生效、沒有 PR，下次 `git checkout <tag>` 還可能被擋或被蓋掉。改制度檔一律改開發副本的路徑。

**建立生效副本（一次）**：

```bash
mkdir -p ~/projects/live
git clone <本 repo 網址> ~/projects/live/agent-relay-kit
cd ~/projects/live/agent-relay-kit
git checkout vX.Y.Z               # 最新的已發佈 tag；Git 提示 detached HEAD 是正常的
./bootstrap.sh <任一已接入的專案名> [專案主 repo 路徑]   # 使用者層連結只要跑一次就全部改指
```

bootstrap 認得「原本指向另一份本 repo clone」的連結（看連結目標的根目錄有沒有 `bootstrap.sh`、`user-settings-fragment.json`、`rules/`），rules、hooks、skills、agents 都直接改指、不留備份，輸出 `🔁 改指`。別的 skill 庫佈署的同名連結照舊只警告、不覆蓋。切到的 tag 如果還沒有這個功能（輸出是 `⚠️ … 已指向別處` 而不是 `🔁 改指`），照 ⚠️ 的提示 `rm` 掉那幾個連結再重跑，跑完再做下方驗證第 5 項清備份。

驗證（全部符合才算切換完成）：

1. `readlink ~/.claude/agent-relay-rules ~/.claude/agent-relay-hooks ~/.claude/skills/* ~/.claude/agents/*`：本 repo 佈署的每一條都指進生效副本。
2. `git -C ~/projects/live/agent-relay-kit describe --tags`：印出的是 tag 本身（正式版或 rc），不帶 `-<數字>-g<雜湊>` 尾巴。
3. 在開發副本改任一 `rules/` 檔（不 commit），`head ~/.claude/agent-relay-rules/<那個檔>` 讀到的內容不變；驗完 `git restore` 改回。
4. 開新 session：`/ko` 在 skill 清單裡、每則訊息的 hook 提醒照常出現、`sed -i` 仍被指令守門擋下。
5. 沒有殘留備份：`find ~/.claude -maxdepth 2 -name '*.bak-*' -type l -exec ls -l {} +` 應沒有指向開發副本的連結。有的話（切到的 tag 還不會自動改指時，rules、hooks、agents 的舊連結會被改名成 `.bak-<時間>`），確認都指向開發副本後再 `rm`。

**升級（生效副本切到新 tag）**：每次有新的正式版或 rc tag（`docs/RELEASING.md` §4）、而且你想用它時做，步驟同「釘住版本」：

```bash
cd ~/projects/live/agent-relay-kit
git fetch --tags origin
git checkout vX.Y.Z               # 新的 tag
```

接著照該版 GitHub Release 的「升級須知」做（要重跑 bootstrap 就在這份重跑；rc 沒有升級須知，看 `git log <上一個 tag>..<新 tag>` 自己判斷），再做上面驗證第 4 項。

**回復（新版有問題，切回上一個 tag）**：

```bash
cd ~/projects/live/agent-relay-kit
git checkout <上一個 tag>
```

symlink 不用動，下一個 session 就讀到舊版。新版若要求過重跑 bootstrap 或合併 settings，回復時照該版升級須知反向處理。緊急修正不另立快速路徑：真的等不及發版時，在生效副本 `git fetch` 後直接 `git checkout <修正的 commit>`，發版後再切回正式 tag。

## 個人層母本目錄

個人層有兩種放法，bootstrap 依「有沒有設環境變數 `PERSONAL_SETTINGS_DIR`」自動判斷：

| | 範本模式（預設） | 版控模式 |
| --- | --- | --- |
| 適合誰 | 第一次用、不想管版控 | 想把個人設定進 git、多台電腦同步 |
| 個人層在哪 | `~/.claude/personal/` 的**真檔**（bootstrap 自 `templates/` 複製，已存在不覆蓋） | 你自己的資料夾（建議放在自己的私人 repo），bootstrap 以 symlink 接到 `~/.claude/personal/` |
| 要做什麼 | 什麼都不用設 | 手動設環境變數（下方） |

版控模式的資料夾長這樣（`PERSONAL_SETTINGS_DIR` 指的就是這一層）：

```text
<個人層母本目錄>/
├── _global.md                 → ~/.claude/personal/_global.md（跨專案：語言、偏好、§0 制度路由表）
└── <專案名>/                  ← 資料夾名＝ ./bootstrap.sh <專案名> 的名字；_ 開頭的不是專案
    ├── PERSONAL.md            → ~/.claude/personal/<專案名>.md
    ├── deploy-target.default  （一行＝該專案主 repo 路徑）
    ├── settings.local.json    → <主repo>/.claude/settings.local.json（可省）
    └── 其他頂層 *.md          → <主repo>/.claude/project-rules/（可省）
```

**⚠️ 需要使用者手動做的（每台電腦一次）**：在 shell 設定檔（例 `~/.zshrc`）加一行，路徑換成這台電腦的實際位置，再開新 shell 或 `source ~/.zshrc`：

```bash
export PERSONAL_SETTINGS_DIR="$HOME/<你的私人 repo>/projects"
```

- 確認：`echo $PERSONAL_SETTINGS_DIR` 印出路徑、`ls "$PERSONAL_SETTINGS_DIR"` 看得到 `_global.md`。
- **只有跑 bootstrap 的當下會讀它**；平常 Claude Code 靠 bootstrap 建好的 symlink，不讀變數。
- **忘了設又重跑 bootstrap**：沒給目標路徑會報錯停下；有給目標路徑就改走範本模式，只印一行「範本模式」提示、不會停下。`~/.claude/personal/` 底下還指得到檔的 symlink 會原地保留不動；指向不存在檔案的死連結會在改任何檔之前報錯停下。重跑前先 `echo` 確認一次。
- 不設這個變數時，bootstrap 預設找本 repo 的 `projects/`（自己 fork 後把個人層放在 repo 內的人可以用）；也不存在就走範本模式。

### 已有個人設定檔怎麼接

已經有自己的偏好檔（例如放在 dotfiles 裡的 `coding-preferences.md`），不用搬進任何結構，在個人層入口檔 import 它：

```markdown
<!-- ~/.claude/personal/_global.md（或該專案的 PERSONAL.md 母本） -->
## 我的既有偏好
@~/dotfiles/ai/coding-preferences.md
```

依官方文件（`code.claude.com/docs/en/memory`「Import additional files」）：

- 相對路徑相對於**寫 import 的那個檔**，不是工作目錄；`@~/…` 家目錄寫法本工作流每個 session 都在用。
- 被 import 的檔可以再 import，**最多 4 層**。
- 寫在 code span（反引號）或 code block 裡的 `@路徑` 不會被 import。
- 專案 `CLAUDE.md` 第一次 import 專案目錄**以外**的檔時，Claude Code 會跳**一次**核准對話框；選拒絕就一直停用、不再問。使用者層 `~/.claude/CLAUDE.md` 的 import 不跳。

注意：

- import 的內容每個 session 都全文載入、佔 context，只放需要常駐的。
- **`setup:` 開頭的機器可讀設定行留在入口檔**：`/setup`、`/ko` 只讀寫 `~/.claude/personal/` 底下那兩份。
- 入口檔（範本）本身也有互動偏好段，跟 import 的檔重疊時要寫明以誰為準（例：刪掉範本重疊的節，或寫「以下方 import 的檔為準」），否則模型不知道聽誰的。
- 想讓這些檔也有版控、雙機同步：放進自己的 git repo，import 路徑不變；不需要改走版控模式。

## 新電腦建置 SOP

> 目標：在一台全新的 Mac 上，重建出跟原本一模一樣的 Claude
> Code 工作環境。照順序做完 5 步就好；每一步都附指令，貼到終端機（Terminal／iTerm2）執行。
> `<...>` 是要換成你自己的值的地方。

### 第 1 步：安裝基本工具

本制度需要三樣：**Claude
Code**（照官方指示安裝）、**git**、**jq**。你的專案是 Node 專案的話，另裝 **nvm** 管 Node 版本（制度本身不需要）。用 Homebrew：

```bash
brew install git jq
brew install nvm                 # 只有 Node 專案需要
nvm install <該專案 node 版本>   # 版本看該專案的 project-facts.md
```

### 第 2 步：下載 agent-relay-kit 與你的專案

```bash
cd ~/projects
git clone https://github.com/pollyPO1986/agent-relay-kit.git
git clone <專案 repo 網址> my-app
```

#### 釘住版本

`git clone` 拿到的是 master 最新內容。想固定在某個發行版本，到 agent-relay-kit 資料夾切到該版的 tag：

```bash
cd ~/projects/agent-relay-kit
git tag --list            # 看有哪些版本
git checkout vX.Y.Z       # 切到該版（Git 會提示目前是 detached HEAD，這是正常的）
```

制度檔是用 symlink 直接讀這個資料夾，所以切到哪一版，所有專案就照哪一版的規則跑。之後要升級，先看
GitHub Release 說明的「升級須知」，再 `git checkout` 新的 tag；要回到最新內容就 `git checkout master`
再 `git pull`。版號的意思見 `docs/RELEASING.md` §1：0.x 期間第二碼變了，代表升級要自己動手。

接著照你專案自己的說明裝相依（例：Node 專案先 `nvm use <版本>` 再 `npm install`，版本看該專案的 `project-facts.md`）。

### 第 3 步：跑佈署腳本

個人層走版控模式的話，**先設好 `PERSONAL_SETTINGS_DIR`**（見上方「個人層母本目錄」），再跑：

```bash
cd ~/projects/agent-relay-kit
./bootstrap.sh my-app ~/projects/my-app
```

（第一個參數＝專案名（有個人層母本目錄時＝它底下的資料夾名），不帶參數會印用法退出；路徑省略時讀該專案 `deploy-target.default`。）它會把制度檔用 symlink 接回專案定位，並建 `~/.claude/CLAUDE.md` 掛上全域個人層。看到一排 `🔗 建立` 或 `✅ 已就位`
就是成功。這個腳本**可以重複執行**，不會弄壞東西；如果目標位置已有舊檔，會先備份成
`.bak-<時間>` 再接上。備份留在原地：專案是 git repo 時，建議在專案的 `.gitignore` 加一行 `*.bak-*`，否則備份會出現在 `git status`（Claude Code 自動加的忽略規則只認 `.claude/settings.local.json` 原檔名）；`settings.local.json` 的備份可能含機密，確認內容後刪掉。備份沒被忽略時，腳本會印 ⚠️ 提醒。例外是 `~/.claude/skills/` 底下的兩種同名情況，都不會覆蓋，只印 ⚠️ 提醒：①已經有指向別處、而且目標還在的連結（例：別的 skill 庫佈署的同名 skill；指向另一份本 repo clone 的不算，會直接改指，見上方「維護者：生效副本與開發副本分開」）；要改用本 repo 的版本，確認那份不再需要後 `rm` 掉該連結再重跑 ②是真資料夾（你自己放的 skill）；不備份的原因是備份會留在 `skills/` 裡，被 Claude Code 當成另一支 skill 載入；要改用本 repo 的版本，把它移到 `~/.claude/skills/` 以外的地方再重跑。

跑完後到專案目錄開一個 Claude Code session 打 **`/setup`**：它會確認全域層已填語言、專案層已有筆記路徑（個人層母本已填好的話，`/setup` 不重問；這台機器還沒有筆記目錄或 `HANDOFF.md` 時，照設定補建後回報現況）。

### 第 4 步：合併使用者層設定

`user-settings-fragment.json` 是要合併進 `~/.claude/settings.json`
的設定，共三項：`permissions.allow`（讓模型讀 `~/.claude/agent-relay-rules`、`~/.claude/agent-relay-hooks` 底下的檔不跳權限詢問；原因見 `rules/KNOWN_ISSUES.md` §6。repo 資料夾不叫 `agent-relay-kit` 時，`//**/agent-relay-kit/` 那兩條要跟著改）、`permissions.ask`（攔 commit、安裝指令）、各組 hooks（Bash 指令守門、HANDOFF 自動快照／提醒、需求卡注入、開場機密掃描）。完整清單見片段 `_comment`。bootstrap 跑完會逐項比對這三項，列出還沒合併的條目（需要 `jq`；沒有 `jq` 時只粗檢查 hooks 與 Read 規則），全部合併了會印 ✅。有缺項時（或 `settings.json` 還不存在時），缺項清單下面會印一行可以直接貼到終端機的合併指令：先把 `settings.json` 備份成 `settings.json.bak-<時間>`，合併結果寫到暫存檔、確認是合法 JSON 才覆蓋；既有設定保留，只補缺的，重複貼不會加出重複項（合併規則在 `tools/merge-user-settings.jq`）。bootstrap 本身不改 `settings.json`，所以指令要你看過再貼；貼完重跑 bootstrap 看到 ✅ 就好。升級到新版後也照這個做：重跑 bootstrap，有印指令就貼。（通知不在片段內——走 Claude Code
內建自動偵測，Ghostty／Kitty／iTerm2 原生桌面通知、免設定；詳 `rules/KNOWN_ISSUES.md` §2。）**這步很重要**——放使用者層才能在所有專案、所有 worktree 生效。不想自己貼指令的話，也可以開一個 Claude
Code session，貼這句——

```text
請用 update-config skill，把 <agent-relay-kit 路徑>/user-settings-fragment.json 的
permissions.allow、permissions.ask、hooks 三項合併進 ~/.claude/settings.json（保留既有設定，不要整檔覆蓋）。
注意：hook 指令的 "$HOME/.claude/agent-relay-hooks/..." 原樣保留、不要展開成絕對路徑。
```

合併完**重啟 session** 才會載入（設定在 session 開場讀取，中途改不可靠——詳
`rules/KNOWN_ISSUES.md`）。

> **資安提醒**：在權限提示選「Yes, and don't ask again」時，Claude Code 會把該指令的允許規則寫進專案的
> `.claude/settings.local.json`——指令裡若直接寫了 token 或密碼，就可能跟著明文存檔。所以需要機密的指令一律用環境變數傳（`$API_TOKEN`），
> 不把值寫進指令。開場機密掃描 hook 會在命中時提醒；舊機搬來的設定想全掃一次：`<agent-relay-kit 路徑>/hooks/secret-scan-session.sh --all`。
> 規則與處置見 `rules/LOCAL_TOOLBOX.md` §2、`rules/KNOWN_ISSUES.md` §1。

### 第 5 步：搬外部筆記（如果需要）

外部筆記資料夾不在本 repo，從舊電腦拷貝（或雲端同步）到新電腦，放哪都可以。接著在每個專案打一次 `/setup`：筆記路徑記在工具包旁邊的本機設定檔 `agent-relay-kit.local`（每台電腦各一份、不進版控），新電腦還沒有這份檔，或帶過來的是舊電腦的路徑，`/setup` 都會問你筆記放在哪，再寫進去。換窗檔＝該目錄的 `HANDOFF.md`，`/ko` 從這裡開工。

> **memory 呢？**
> 可以什麼都不做——CLAUDE.md 的制度路由已指向所有制度檔，新 session 讀得到一切，memory 會隨使用自然重新累積。想跟舊機完全一致，就照個人層母本裡該專案的 memory 重建指引（若有）。

### 建置後驗證（4 項，一分鐘）

1. 終端機執行 `ls -la ~/.claude/personal/`——版控模式下 `_global.md` 與 `my-app.md` 都顯示 `->` 指向個人層母本目錄就對了（範本模式是真檔）；`cat ~/.claude/CLAUDE.md` 要有 `@~/.claude/personal/_global.md` 這行（專案 CLAUDE.md 本身入版控、clone 就有，不用驗 symlink）。
2. 在專案目錄開一個 Claude Code session，問它「制度路由在哪」——答得出
   `~/.claude/agent-relay-rules/` 各檔＝CLAUDE.md＋個人層 import 載入成功。再請它讀其中任一檔，不跳權限詢問＝Read 允許規則已合併。
3. 隨便讓它回一句話，回合結束會跳桌面通知（Ghostty／Kitty／iTerm2 內建；沒出現先查 macOS
   系統通知權限有沒有給該終端機 App）＝通知管道正常。
4. 請它試跑一個
   `git commit`——終端機跳出權限詢問（inline 確認）＝commit 攔截生效。⚠️ 攔截比對的是指令文字，換個寫法就會漏（全文見
   `rules/KNOWN_ISSUES.md` §1）；不自動 commit 的第一道防線是協作協定本身。

若第 3、4 項沒反應，依序檢查：①第 4 步的使用者層合併做了嗎、改完有重啟 session 嗎；②用 iTerm2 的話，escape-sequence 通知要手動開（位置見 `rules/KNOWN_ISSUES.md` §2）；③其餘見 `rules/KNOWN_ISSUES.md`。

**日常提醒**：每次用 `claude --worktree` 建新 worktree 後，重跑一次第 3 步的
`bootstrap.sh`（把 CLI 生成的 settings 快照接回母本，維持設定單一資料源）。通知與 commit 攔截在使用者層、不受此影響；在 session 內可用
`!` 前綴直接跑：

```bash
! <agent-relay-kit 生效副本路徑>/bootstrap.sh my-app <專案主 repo 路徑>
```

路徑只有在「有個人層母本目錄、而且這個專案已經收編進去」時可以省略；範本模式（沒有母本目錄）省略路徑會直接報錯退出。

## 日常使用時機：何時跑 `bootstrap.sh`？何時下 `/setup`、`/ko`、`/audit-workflow`？

> 四個東西層次不同，別搞混：
>
> - **`bootstrap.sh`＝接水管**——把制度檔 symlink 到 Claude
>   Code 讀取的定位；在終端機跑，接好就一直通。
> - **`/setup`＝填表**——每台機器一次（語言）＋每個專案一次（筆記 profile、筆記位置、進不進版控）；寫進兩層個人層、建 `HANDOFF.md` 與 profile 骨架。已填過再打不重問，缺的筆記目錄或 `HANDOFF.md` 照設定補建後回報現況。在對話裡打。
> - **`/ko`＝開工儀式**（KO＝**K**ick-**o**ff，啟動／開工；前身叫 `/orient`）——每次開新 session 時，讓模型真的讀完 `HANDOFF.md` 與它指名的檔再開工；不問問題、缺檔即停。在對話裡打。
> - **`/audit-workflow`＝定期健檢**——隔一陣子讓模型把制度檔跟現實對帳、抓出過期資訊；在對話裡打。

### 需要跑 `bootstrap.sh` 的情境（在終端機跑）

- ✅ **新電腦建置**（SOP 第 3 步）——第一次接上所有 symlink。
- ✅ **每次 `claude --worktree`
  建了新 worktree 之後**——把 CLI 生成的 settings 快照接回母本（session 內可用
  `! <agent-relay-kit 生效副本路徑>/bootstrap.sh <專案名> <專案主 repo 路徑>` 直接跑；省略路徑的條件同上；生效副本見「維護者：生效副本與開發副本分開」）。
- ✅
  **agent-relay-kit 資料夾搬了位置／改了名**之後——symlink 是絕對路徑，搬家就斷，要重接。
- ✅
  **新增了「會佈署的東西」**之後——個人層母本目錄裡的新專案資料夾或專案頂層新 .md、新使用者層 skill（`skills/<新名>/`）、新自訂 agent（`agents/<新名>.md`）。
- ✅ **懷疑 symlink 斷了**——模型突然「不知道制度路由」時，先 `ls -la`
  驗證，斷了就重跑（腳本冪等、重跑不會壞）。
- ❌
  **不需要跑**：只是「修改」既有制度檔的內容——symlink 指向不變，母本存檔即生效（新 session 就會讀到）。生效副本與開發副本分開的維護者，改的是開發副本，要等發版、生效副本切到新 tag 才生效（見上方「維護者：生效副本與開發副本分開」）。

> **改了 `bootstrap.sh` 本身之後**：先跑 `bash tests/run-bootstrap-smoke.sh`（本 repo 根目錄；全在暫存目錄裡跑，不碰你的 `~/.claude`、個人層母本與專案；預設用 `/bin/bash` 執行 bootstrap，macOS 上就是內建 bash 3.2）。全綠再開 PR；CI 會在 Linux 與 macOS 各跑一次。

### 需要下 `/ko` 的情境（在 Claude Code 對話裡打）

> `/ko` 是 Kick-off 的縮寫，指令資料夾為 `skills/ko/`。舊名 `/orient` 已停用，文件中若看到請當作 `/ko`。

- ✅
  **開全新 session 接續專案開發**——取代手貼長換窗指令：模型會實讀筆記目錄的 `HANDOFF.md`＋它「必讀」清單指名的檔案，回報開工摘要（現況、下一步、要注意的事，附已讀檔案與 HANDOFF 人工段行數）才開工。後面可以直接接任務（如
  `/ko 接著做 X`），不接就會停下等你指示。
- ✅ **換窗之後**（context 壓縮、開新視窗、`/clear` 後要繼續原工作）。
- ✅ **session 中途模型表現得「像沒讀過規範或筆記」**——用 `/ko`
  讓它重新讀一次，比口頭提醒可靠（看開工摘要就知道它接到哪裡）。
- ❌
  **不需要下**：快速問答、與專案進度無關的 session（問個語法、查個套件）——ko 會多花一輪讀檔，殺雞不用牛刀。

### 需要下 `/audit-workflow` 的情境（在 Claude Code 對話裡打）

- ✅
  **milestone 收尾／換 phase 的收尾日**——制度最常在這種節點後過期（定案、改名、完成事項沒回寫文件）。
- ✅
  **大改 harness 之後**——動過 settings／hooks／skills／symlink、或做過檔名改制，跑一次把相關文件對齊現實。
- ✅
  **隔久沒掃、懷疑文件過期**——發現制度檔說法跟現實對不上（檔名找不到、版本號不符），與其人工翻，不如直接掃。
- ❌
  **不需要下**：日常開發 session——掃描會派多個 subagent 讀遍全部制度文件，成本不小；有節點再跑。
- 它**只掃描回報、不會自己改**：結果分「確定過期／存疑」兩級＋修法分級（🟢🟡🔴），全部等你拍板才修。

### 需要跑 `tools/` 的情境（在終端機跑，或請模型代跑）

`checkDocRefs.mjs`、`checkReadmeSync.mjs` 只要 Node、零套件依賴、只讀不改檔；`token-usage.sh` 要 jq，跑完會寫一個本月記號檔 `~/.claude/state/token-usage.last`（給 `/ko` 判斷要不要提醒），不改任何專案檔。完整參數與判讀方式只寫在權威處，這裡只列用途與時機。

**`tools/checkDocRefs.mjs`——文件引用機械檢查**

- 用途：掃文件裡的檔案路徑、`npm run` script 名、主 repo `CLAUDE.md` 寫的套件版本，以及本 repo 文件裡「`X.md` §N」的章節引用，找出「文件說有、實際沒有」的地方。只找機械可驗的錯；內容過期、雙源這類語意問題交給 `/audit-workflow`。
- 最短指令（在本 repo 根目錄）：`node tools/checkDocRefs.mjs --repo <專案主 checkout> --workflow .`
- 只檢查本 repo 自己（不需要專案）：`node tools/checkDocRefs.mjs --workflow .`；本 repo 的 GitHub Actions（`.github/workflows/doc-refs.yml`）在每個 PR 與 push 到 master 時跑的就是這一條。
- ✅ 什麼時候跑：跑 `/audit-workflow` 前先快篩一次（skill 本身也會跑）；大量改名、搬檔之後。
- ❌ 不用跑：日常開發 session。
- 完整用法（兩種跑法各檢查什麼、誤中怎麼登白名單、`--repo` 的前提）：`rules/MAINTENANCE_AND_LETTER.md` §一-5-1。

**`tools/checkReadmeSync.mjs`——兩語系 README 結構比對**

- 用途：比對 `README.md`（權威）與 `README.en.md`（翻譯）的骨架：標題的順序與層級、程式碼區塊的數量／語言標記／行數、相對連結與圖片路徑。不比文字內容；判斷依據寫在工具檔頭註解。
- 最短指令（在本 repo 根目錄）：`node tools/checkReadmeSync.mjs`
- ✅ 什麼時候跑：改了任一份 README 之後。CI（`.github/workflows/doc-refs.yml` 的第二步）在每個 PR 與 push 到 master 時也會跑，失敗顯示在 `check-doc-refs` 檢查底下。
- ❌ 不用跑：沒動 README 的時候。
- 失敗時：照訊息把 `README.en.md` 改成跟 `README.md` 相同的結構；中文版本身改錯就先修中文版。

**`tools/token-usage.sh`——每月用量盤點**

- 用途：統計本機 Claude Code session 的 token 用量，換算成 API 牌價等值成本，看各週趨勢與型號佔比。訂閱制的實際配額權重沒有公開資料，數字只能看趨勢和比例。
- 最短指令（在本 repo 根目錄）：`bash tools/token-usage.sh 4`（回看 4 個完整週＋本週）
- ✅ 什麼時候跑：每月一次。`/ko` 發現本月還沒跑就會提醒一行；你說「跑用量盤點」模型才跑。
- ❌ 不用跑：同一個月已經跑過（`/ko` 不會再提醒）。
- 權威說明：`rules/MAINTENANCE_AND_LETTER.md` §一-6。

### 心法：為什麼 `/ko` 要回報開工摘要、`/audit-workflow` 只報不修

`/ko` 要模型實讀換窗檔與必讀清單，再回報開工摘要，讓你在它動手前看得到它接的是哪件事、有什麼要注意。這是真實發生過的教訓：只貼半段換窗指令，模型沒實讀規範與筆記就開工了。`/audit-workflow`
的「文件過期」則必須附物證（ls／grep／diff 結果）才算數，寫不出佐證的發現自動降級成「存疑」；而修改權留在你手上——模型只交證據，不代做決定。

## 接入新專案（bootstrap 已支援多專案；建議採知識歸位分層）

1. **專案技術知識放該專案 repo（入版控）**：root
   `CLAUDE.md`（專案事實版，結尾加一行 `@~/.claude/personal/<新專案名>.md`
   掛個人層）＋ `project-facts.md`／`review-checklist.md`（放在專案 `docs/` 底下）
   （可先從既有專案的複製改寫）。
2. 個人層二選一：**(a) 範本模式**（什麼都不建，bootstrap 會自 `templates/` 複製真檔到 `~/.claude/personal/<新專案名>.md`，之後由 `/setup` 填）；**(b) 版控模式**（有個人層母本目錄、已設 `PERSONAL_SETTINGS_DIR`）：一行指令收編或新增——

   ```bash
   ./bootstrap.sh --adopt <新專案名> /path/to/repo
   ```

   會在母本目錄建 `<新專案名>/`：個人層已有真檔（範本模式建的）就搬進去當 `PERSONAL.md`，沒有就從範本建；寫 `deploy-target.default`（路徑在家目錄底下時寫成 `~/…`，換機也能用）；再照一般流程佈署，真檔備份成 `.bak-*`、換成 symlink。跑完到母本 repo commit。沒設變數、母本已有該專案、路徑不存在、個人層是 symlink，一律報錯停下。之後要加個人 permissions 就在該資料夾放 `settings.local.json`；跨專案偏好與 §0 路由表不要抄進來——住同目錄的 `_global.md`。
3. 佈署：`./bootstrap.sh <新專案名> /path/to/repo`（版控模式且有 `deploy-target.default` 時路徑可省；`--adopt` 已含這步）。腳本開頭會印出這次用的母本目錄與來源；`~/.claude/personal/` 底下若有照這次設定修不好的死連結，會在改任何檔之前報錯停下。設了 `PERSONAL_SETTINGS_DIR`、母本沒有這個專案、本機卻已有個人層真檔時，也會先停下，提醒你可能漏了 `--adopt`（確定只要範本模式就改用 `--no-adopt`）。腳本依資料夾內容自動決定連什麼：PERSONAL.md →
   `~/.claude/personal/`（沒有母本＝自範本複製）、settings.local.json → `.claude/`、其餘頂層 `*.md` →
   `.claude/project-rules/` 逐檔連結；通用層 `rules/` 與使用者層 `skills/`
   所有專案共用。（舊模式相容：資料夾內若有 `CLAUDE.md`
   母本，仍會 symlink 到 repo root——僅供 CLAUDE.md 尚未入版控的專案用。）
4. 確認該專案的 `.gitignore` 排除 `.claude/*` 但保留
   `!.claude/settings.json`（團隊設定入版控；bootstrap 會檢查
   `settings.local.json` 是否被 ignore 並警告）。
5. **到專案目錄開 session 打 `/setup`**：問筆記 profile（`notes-lite`＝只有 `HANDOFF.md`；`notes-topics`＝完整筆記架構；或你自寫的 `notes-*`）、筆記位置、進不進版控，寫進個人層並建 `HANDOFF.md`，再照所選 profile 的骨架範本建其餘檔（notes-topics 的 Phase 劃分與第一個 sprint 由你拍板）。

佈署規則本身寫在 `bootstrap.sh` 開頭註解；改腳本邏輯仍屬 🔴 級（先問使用者）。
