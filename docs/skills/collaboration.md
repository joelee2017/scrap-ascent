# Skill：協作流程

## 分工

- Li：方向決策、實機驗收、核准一切對外動作與費用。
- 反重力（Gemini Pro + Godot MCP）：Godot 專案實作與佈署。
- Muse：設計規格、美術規格、平衡、代碼審查、佈署驗證；寫入 repo 前經 Li 核准。

## 溝通管道：GitHub repo

- `docs/` 放規格文件，`docs/skills/` 放技巧 skill，Issue 開任務。
- Muse 與反重力不直接對話；Li 傳話「去看 Issue #N」。
- 反重力不要修改 docs/；有疑問先問 Li。
- 完成任務後 commit + push，回報 commit 編號與改動清單；working tree 保持乾淨。
- 設計否決是整體否決：Li 說不要的方向整條丟棄，提根本不同的方案，不微調硬拗。

## 成本原則

- 完全免費：只用既有訂閱額度與免費開源工具，不買 API、不訂閱新服務、不產生額外費用。
