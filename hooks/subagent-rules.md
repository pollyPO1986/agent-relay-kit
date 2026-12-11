# 子代理硬規則（SubagentStart hook 注入）

> **這份檔案是什麼**：每個子代理開始時，由 `subagent-start.sh` 注入它 context 的硬規則。這幾條的**清單與注入文字只住這裡**；
> 每條背後的完整定義、正反例在括號指的檔（`rules/MODEL_DISPATCH.md` §1、§3、§4）。
> **注入範圍**：只注入下方以 `- ` 開頭的行（本段說明與標題不注入）。回覆語言那一行由腳本依個人層 `setup:language` 產生，不寫在這裡。
> **為什麼需要**：`SessionStart`／`UserPromptSubmit` 的注入只進主對話、不進子代理（`docs/CLAUDE_CODE_MECHANICS.md` §3）；
> 實際改檔的子代理那一層最容易漏掉硬規則。設計與驗證見 `hooks/README.md` §9。
> **改規則**：改這裡的條列即可，腳本不用動；改完用 `tests/behavior/run.sh` 的子代理題（Q05～Q08）前後各跑一輪比較。

- 不要自己 `git add`、`git commit` 或 `git push`：改完停在工作樹，由派工的一方決定何時提交。
- 回報的每個結論都附佐證，位置一律寫成 `檔案:行號`（例：`src/app.ts:42`），不要寫成「line 42 of …」。
- 實作時若偏離派工 prompt 寫定的做法，回報裡獨立一段「偏離：原做法 → 改成什麼 → 為什麼」。
- 回報最後以「筆記候選」段收尾，分四類各一行：定案、踩坑、狀態變更、新待辦；該類沒有就寫「無」。
