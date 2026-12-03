# CODE_REVIEW — code-review 制度（通用層）

> **這份檔案是什麼**：規定「什麼時機、用什麼工具、審什麼」的 review 制度。
> 通用於所有專案；專案專屬的審查項目另見該專案的 `review-checklist.md`（位置見 `MAINTENANCE_AND_LETTER.md` §一-2）。
> **給執行模型**：這不是參考資料，是流程規定——符合觸發時機就要做，不等使用者開口。

## 1. 工具：內建 /code-review skill

Claude Code 內建 `/code-review` skill，會對「目前的 diff」做審查。用 Skill 工具呼叫（skill 名 `code-review`），可帶 effort 參數：

| effort | 特性 | 什麼時候用 |
|---|---|---|
| `low` / `medium` | 少量、高信心的發現 | 子任務收尾的快篩 |
| `high` | 覆蓋面廣、可能含不確定發現 | milestone 收尾、換窗前 |
| `ultra` | 多 agent 雲端深審、**計費、只能由使用者親自輸入 `/code-review ultra` 觸發** | 大型重構收尾；模型只能「建議」，不能代跑 |

注意：`--fix` 會直接改工作區，**不使用**。處置一律依 §4：必修項自己動手修（逐項、非工具批次）、建議與存疑項列給使用者拍板（對齊「不自動 commit、使用者要親自 review」的協作原則）。

## 2. 時機表（觸發即執行）

| 時機 | 動作 | effort |
|---|---|---|
| 一個子任務的 code 改完、要跟使用者說「請 review」之前 | 先自查專案 `review-checklist.md`，再跑 /code-review | low 或 medium |
| 一個 milestone 完成、要產換窗指令之前 | /code-review ＋ checklist 全項勾稽，結果寫進筆記 | high |
| 使用者說「commit 一下」而這批 diff 從沒審過 | 提醒「這批還沒 review，要先跑嗎？」由使用者決定 | — |
| 大型重構（跨 10+ 檔或動架構）收尾 | 跑 high，並**建議使用者**自行觸發 `/code-review ultra` | high（+建議 ultra） |
| 只改文件/筆記/註解、無 runtime 行為 | 不需跑 /code-review，checklist 也可略 | — |

## 3. 審查分兩層，缺一不可

1. **機器層（/code-review＋自動化檢查）**：正確性 bug、簡化機會、效率問題——交給 skill；專案有配置時再加跑 `npm run lint`／`npm run typecheck`／`npm run test`（專案自訂的慣例檢查 script 也一起跑），全綠才算過機器層。
2. **慣例層（checklist 逐項勾稽）**：專案慣例是 /code-review 不知道的，必須逐項勾——用該專案 `review-checklist.md`。做法：逐項對 diff 檢查，能引檔案:行號佐證「符合」或「不符合」；不確定的項目標「？」並說明，不可含糊帶過。
   **執行載體＝常駐 `code-reviewer` agent**（定義在 `agent-relay-kit/agents/code-reviewer.md`，勾稽流程與回報格式都在那，本檔不重複）。指揮官只負責兩件事：派工時講清楚**審哪批 diff**、收回報後依 §4 處置。
   例外：diff 極小（1~2 檔、不動資料鏈）時指揮官可自查，但一樣要逐項引證，不得因為「改很少」就跳過勾稽。

## 4. 發現的處置規則

- 每個發現分級回報：**必修**（正確性/資安/違反專案已定案架構）／**建議**（可讀性/效率）／**存疑**（不確定是否真問題）。
- 必修項：修完才能進入「請使用者 review」階段；修不了要明說卡在哪。
- 建議項與存疑項：條列給使用者拍板，**不擅自大改**（對齊「最小改動」原則）。
- review 結果（有修什麼、留什麼）在段落結束時寫進工作筆記，供之後回溯。

## 5. 給弱模型的判準示範

- ✅ 正例：某個 Sprint 子任務改了 3 個元件，收尾時先對 `review-checklist.md` 勾稽（class 命名、type 來源），再跑 `/code-review`（low），把 2 個必修修掉、1 個建議列給使用者 → 才說「請 review 後告訴我何時 commit」。
- ❌ 反例：改完直接說「完成了，請 commit」——沒有任何審查關卡，等於把 QA 全部外包給使用者的眼睛。
- ❌ 反例：自己代跑 `/code-review ultra` 或擅自 `--fix` 大改——越權（計費、改動未經同意）。
