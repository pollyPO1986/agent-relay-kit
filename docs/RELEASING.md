# RELEASING — 版號與發版

> **這份檔案是什麼**：agent-relay-kit 怎麼定版號、怎麼發 GitHub Release。讀者是維護者，
> 以及代維護者發版的模型。使用者不用讀這份：要知道升級該做什麼，看 GitHub Release 說明的
> 「升級須知」就好；要釘住某個版本，見 `docs/SETUP.md`「釘住版本」。
> **不開 `CHANGELOG.md`**：給人看的版本說明寫在 GitHub Release；給模型看的修改緣由寫在各檔
> 檔尾的變更紀錄表。兩邊讀者不同，不合成一份。

## 1. 判準：一個問題決定版號

版號採語意化版號（SemVer，Semantic Versioning）2.0.0 的三段 `X.Y.Z`。本 repo 沒有程式 API，
「相容」改用這一題判斷：

> **已經裝好的使用者 `git pull` 之後，不自己動手的話，有沒有東西會壞？**

「壞」＝原本能用的功能失效，或模型讀到的行為和文件寫的不一樣。「拿不到新東西」不算壞。

| 類別 | 判準 | 例 | 1.0.0 之後 | 0.x 期間 |
| --- | --- | --- | --- | --- |
| 要動手 | 不動手會壞 | skill 或 agent 改名、刪除（舊連結斷掉）；`rules/` 既有章節重編號或刪節（個人層覆寫的條號會對不到）；`user-settings-fragment.json` 的 hook 腳本改名或改鍵；Read 允許規則的路徑變了；個人層的 `setup:` 鍵改名或格式變了；repo 改名 | 升第一碼 MAJOR | 升第二碼 |
| 新增或改行為 | 不動手不會壞，pull 後行為就變了，或多了可選的新東西 | 新增或改寫規則、判準；hook 腳本改行為；新增 skill（要重跑 `bootstrap.sh` 才用得到，不跑也不會壞）；個人層範本加新段落（已複製出去的真檔不會自動更新，照舊能用） | 升第二碼 MINOR | 升第三碼 |
| 只改措辭 | 規則意思不變 | 錯字、斷掉的引用、說法更清楚、指標更新 | 升第三碼 PATCH | 升第三碼 |
| 不影響已安裝的使用者 | 改的東西不會佈署到使用者那邊 | CI、Issue 表單、PR 範本、README 截圖、`tools/` 檢查腳本 | 不單獨發版，跟下一版一起發 | 同左 |

- **一版有多個 PR**：取等級最高的那一類決定版號。
- **0.x 期間的規則是本 repo 自己的約定，不是 SemVer 規定的**。SemVer 只說 0.x 是開發初期、
  任何東西都可能變（規格第 4 條），沒有規定破壞性改動要升哪一碼。本 repo 讓「要動手」升第二碼，
  其餘升第三碼，讓使用者看第二碼有沒有變，就知道要不要讀升級須知。
- **什麼時候發 1.0.0**：由維護者決定。SemVer 常見問答的參考判準：已經有人在實際使用、依賴它，
  就該是 1.0.0 了。

### 判斷例

| 改動 | 類別 | 理由 |
| --- | --- | --- |
| 制度檔佈署位置從專案 `.claude/rules` 搬到 `~/.claude/agent-relay-rules`，hooks 入口改名 | 要動手 | 不重跑 bootstrap，新路徑不存在，路由表指過去讀不到；不改 settings，讀規則檔每次跳權限詢問 |
| 需求卡規則補上「只回『開始派工』時怎麼解讀」 | 新增或改行為 | hook 讀的是 symlink 後面的母本，pull 完下個 session 就生效，不用動手 |
| 新增 Issue 表單、變更紀錄改成泛稱 | 不影響已安裝的使用者（＋措辭） | 表單在 GitHub 上，不佈署；變更紀錄只改字 |
| `user-settings-fragment.json` 只改 `_comment` 說明 | 只改措辭 | 合併的是三個鍵，`_comment` 不進使用者的 settings |

## 2. 發版步驟

以下 `gh` 指令都要在本 repo 資料夾裡跑（repo 由 git remote 決定）。

1. **對齊 master，確認 CI 是綠的**：

   ```bash
   git checkout master
   git pull --ff-only
   gh run list --branch master --limit 5   # 最近幾次都要是 success
   ```

2. **列出上一版之後的改動**：第一次發版沒有上一個 tag，就看全部。

   ```bash
   git describe --tags --abbrev=0 --exclude '*-rc.*'   # 上一個正式版 tag（跳過 §4 的 rc tag）
   git log <上一個tag>..master --oneline               # 這一版包含的 commit
   ```

3. **逐個 PR 分類，決定版號**：照 §1 的表格。PR 說明裡「會影響已安裝的使用者嗎」那題是作者
   當時的判斷，發版時要再核一次。
4. **寫升級須知**：存成暫存檔（不要放進 repo），格式見 §3。
5. **照升級須知實際升級一次**：維護者的生效副本（`docs/SETUP.md`「維護者：生效副本與開發副本分開」）要等發版後才升級，
   升級須知寫錯，發版後才會發現，所以發版前在暫存目錄從上一版的乾淨安裝模擬一次。第一次發版沒有上一版，跳過。

   ```bash
   T="$(mktemp -d)"
   git clone -q --branch <上一個tag> . "${T}/kit"          # 上一版的乾淨安裝
   mkdir -p "${T}/home" "${T}/demo"
   env -u PERSONAL_SETTINGS_DIR HOME="${T}/home" bash "${T}/kit/bootstrap.sh" demo "${T}/demo"
   git -C "${T}/kit" fetch -q origin && git -C "${T}/kit" checkout -q origin/master   # 模擬使用者 git pull
   # 照升級須知逐項做（要重跑 bootstrap 就重跑，指令同上；要合併 settings 就照須知合併進 ${T}/home/.claude/settings.json）
   find "${T}/home/.claude" -maxdepth 2 -type l ! -exec test -e {} \; -print   # 死連結要是 0 筆
   ```

   通過條件：死連結 0 筆；bootstrap 沒有印出升級須知沒提到的 ⚠️。不通過就回頭改升級須知（或改版號類別）。
6. **建草稿 Release**：tag 不存在時，`gh` 會用 master 最新狀態自動建立。`--notes` 的內容會
   接在自動產生的 PR 清單前面。`--notes-start-tag` 一定要指上一個正式版：不指定時由 GitHub 自己選起點，
   有 rc tag 時會不會從 rc 開始算沒有實測過；從 rc 開始算的話，PR 清單會漏掉 rc 之前的改動。

   ```bash
   gh release create vX.Y.Z --target master --title vX.Y.Z \
     --generate-notes --notes-start-tag <上一個tag> \
     --notes "$(cat <升級須知暫存檔>)" --draft
   ```

7. **在瀏覽器檢查草稿**：升級須知在最前面，PR 清單沒有漏。
8. **正式發佈**：

   ```bash
   gh release edit vX.Y.Z --draft=false
   git fetch --tags origin                 # 把新 tag 拉回本機
   ```

9. **把生效副本升到新版**：維護者分開了生效副本時，新版到這一步才對自己的 session 生效。升級、
   驗證、出問題時切回上一個 tag 的步驟，全文見 `docs/SETUP.md`「維護者：生效副本與開發副本分開」。
   沒分開的維護者，在唯一那份 clone `git checkout master && git pull --ff-only` 就已經是最新內容，跳過。

先手動發版。發過幾次、步驟穩定之後，再評估要不要改成自動化。

## 3. 升級須知格式（每次固定四項）

每一項都要寫，沒有就寫「不用」，讓使用者確定自己沒漏看。做法參考 Kubernetes：會讓使用者
必須動手的改動，在 release note 裡標「action required」，提醒升級前先讀。

```markdown
## 升級須知

- **重跑 bootstrap.sh**：要／不用（要的話寫原因，例：新增了 skill `xxx`）
- **重新合併 settings 片段**：要／不用（要的話寫改了哪個鍵，例：`hooks.SessionStart` 多一組）
- **個人層範本**：有變／沒變（有變的話寫改了哪段、要不要手動補到自己的個人層）
- **筆記 profile**：有變／沒變（有變的話寫已在用的專案要不要跟著改）
```

- 「要動手」類的版本，這四項裡至少有一項是「要」或「有變」，而且要寫清楚怎麼做。
- 寫給已安裝的使用者看：用他們手上看得到的檔名和指令，不寫 PR 編號當說明。

## 4. 預發佈 tag（rc）：正式版之間給生效副本停靠

**為什麼要有**：正式版一批才發一次（例：累積 2～3 批工作），release note 才不會一個 PR 一份。但維護者的
生效副本（`docs/SETUP.md`「維護者：生效副本與開發副本分開」）要停在有名字、能切回去的點，等不到正式版。
rc tag 就是這種點：只打 git tag，不發 GitHub Release。

- **命名**：`v<下一個正式版號>-rc.<N>`，N 從 1 起算，同一個正式版號底下遞增。例：v0.1.3 之後第一個 rc＝`v0.1.4-rc.1`，
  再來是 `v0.1.4-rc.2`；發了 v0.1.4 之後，下一個 rc 是 `v0.1.5-rc.1`。版號照 §1 判準預估；累積中類別升級了
  （例：中途出現「要動手」類改動），下一個 rc 就改用新版號，例 `v0.2.0-rc.1`，舊的 rc 不用刪。
  SemVer 規定 `0.1.4-rc.1` 排在 `0.1.4` 之前（規格第 9、11 條），排序不會亂。
- **什麼時候打**：master 上有維護者自己想先用的改動（例：一次 bootstrap 修正合併了）。不是每個 PR 都要打。
- **不做的事**：不發 GitHub Release、不寫升級須知（使用者不會看到 rc；升級須知在正式版一次寫完）。
- **步驟**（在開發副本跑）：

  ```bash
  git checkout master && git pull --ff-only
  git tag -a vX.Y.Z-rc.N -m "vX.Y.Z-rc.N"   # 打在 master 最新的 commit
  git push origin vX.Y.Z-rc.N
  ```

  接著把生效副本切到這個 tag（步驟同 `docs/SETUP.md` 該節的「升級」）。這次累積的改動如果要求重跑 bootstrap
  或合併 settings，自己照做——rc 沒有升級須知，看 `git log <上一個 tag>..vX.Y.Z-rc.N` 判斷。
- **發正式版時**：照 §2 做，第 2 步找上一版要跳過 rc（指令已加 `--exclude`），第 6 步一定要帶
  `--notes-start-tag <上一個正式版>`。

## 變更紀錄

| 日期 | 變更 |
| --- | --- |
| 2026-12-04 | 初版：「不動手會不會壞」判準四類、0.x 期間的版號約定、手動發版步驟、升級須知固定四項。判斷例取自舊 repo PR 試分級。 |
| 2026-12-04 | 判斷例「repo 改名、`claudeMdExcludes` 樣式」換成「制度檔佈署位置搬家、hooks 入口改名」（`claudeMdExcludes` 已不再使用）；「要動手」類例子同步。 |
| 2026-12-09 | §2 新增第 5 步「照升級須知實際升級一次」：在暫存目錄裝上一版、模擬 pull 到 master、照須知操作、查死連結；原第 5～7 步順延為 6～8（技術審查第 2 批：維護者經 symlink 跟 master，平常不會走升級路徑）。 |
| 2026-12-10 | §2 第 5 步理由改寫（維護者改用生效副本後，升級須知錯了要發版後才會發現，不再是「經 symlink 跟 master」）；新增第 9 步「把生效副本升到新版」，全文指向 `docs/SETUP.md`「維護者：生效副本與開發副本分開」。緣起：事前驗屍派工，生效中的制度與開發副本分開。 |
| 2026-12-10 | 新增 §4「預發佈 tag（rc）」：正式版累積一批才發，中間用只打 git tag、不發 Release 的 `vX.Y.Z-rc.N` 給生效副本停靠（命名、時機、步驟、類別升級時換版號）；§2 第 2 步找上一版加 `--exclude '*-rc.*'`（暫存副本實測：不排除會找到 rc），第 6 步加 `--notes-start-tag`（`gh` 2.106.1 說明有此選項）。緣起：使用者要求 bootstrap 頻繁修改期間 release note 不要一個 PR 一份，選定 rc tag＋批次正式版。 |
| 2026-12-15 | §1「要動手」類例子補「`rules/` 既有章節重編號或刪節」（個人層覆寫的條號會對不到）。緣起：事前驗屍 H4。 |
