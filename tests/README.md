# tests/：給維護者用的測試

> 只是使用工具包，不需要跑這些測試。`bootstrap.sh` 不會佈署這個資料夾，它對你的 Claude Code session 沒有任何作用。
> For maintainers only: you don't need to run these tests just to use the kit. `bootstrap.sh` doesn't deploy this folder.

## 什麼時候要跑

你改了下面任何一處，就是維護者，改完要跑對應的測試：

- 改了 `hooks/` → `run-bash-guard-tests.sh`、`run-hook-tests.sh`。改 hook 要在碰不到線上的地方改（生效副本與開發副本分開時＝開發副本；沒分開時＝worktree）、測試全過才合回，做法見 `rules/KNOWN_ISSUES.md` §4「hook 腳本有語法錯誤」條。
- 改了 `bootstrap.sh` → `run-bootstrap-smoke.sh`。
- 改了 `tools/` → 直接跑那支工具確認結果（例：`node tools/checkDocRefs.mjs --workflow .`）；這個資料夾沒有 `tools/` 的測試。
- 改了 `rules/` 或 `hooks/` 的規則文字或注入內容、或 Claude Code 升版之後 → 行為評測 `behavior/run.sh`，改之前與改之後各跑一輪比較。它量的是模型有沒有照規則做，會花額度（一輪約 US$6～8）、結果有隨機性，所以不進 CI。

## 有哪些

| 檔案 | 測什麼 | 跑法（任何位置皆可） |
| --- | --- | --- |
| `run-bash-guard-tests.sh`＋`bash-guard-cases.tsv` | `hooks/bash-guard.sh` 指令守門：該擋的擋、該放行的放行（案例住 tsv，改正則前先加案例） | `bash tests/run-bash-guard-tests.sh` |
| `run-hook-tests.sh` | 換窗快照三支（autosnapshot／remind／locate）、需求卡 hook、子代理硬規則 hook、開場機密掃描、跨 repo 改檔詢問、本機設定檔讀寫入口（`tools/machine-paths.sh`） | `bash tests/run-hook-tests.sh` |
| `run-bootstrap-smoke.sh` | `bootstrap.sh` 的佈署結果：連結建得對、該保留的沒被動、該停下的有停下 | `bash tests/run-bootstrap-smoke.sh` |
| `behavior/run.sh`＋`behavior/cases/`＋`behavior/CASES.md` | 行為評測：模型在真實環境（你的 hooks、CLAUDE.md、ask 規則）下有沒有照規則做；題目與判準見 `CASES.md` | `bash tests/behavior/run.sh -n 3`（每題 3 次；環境變數與花費上限見腳本開頭） |

- 前三支：全部符合＝exit 0；有不符會列出來並 exit 1。行為評測輸出結果表（每題通過次數、花費），只有對照題失敗時 exit 1。
- `run-hook-tests.sh` 與 `run-bootstrap-smoke.sh` 在暫存目錄裡用假的 HOME 跑，不碰你真的 `~/.claude`、個人層與筆記。
- 每個 PR 的 CI（`.github/workflows/shell-checks.yml`）都會跑前三支；行為評測不進 CI。
