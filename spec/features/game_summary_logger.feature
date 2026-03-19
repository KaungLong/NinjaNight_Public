# 遊戲摘要日誌去重寫入
# 純邏輯層測試（已完整覆蓋）：
#   GameSummaryLoggerTests — appendRevealSummaryIfNeeded / appendScoringSummaryIfNeeded /
#                            appendFinishedSummaryIfNeeded 去重行為與 reset

Feature: 遊戲摘要日誌去重寫入
  遊戲過程中，Reveal / Scoring / Finished 三個階段各自寫入一條摘要日誌。
  因狀態流可能多次觸發，需依回合數（Reveal / Scoring）或勝利者組合（Finished）去重，
  確保每個情境只寫入一次。

  Rule: Reveal 摘要 — 按回合去重

    Scenario: 第一次進入 reveal 階段，寫入摘要
      Given 遊戲處於第 1 回合 reveal 階段且有 roundResult
      When 呼叫 appendRevealSummaryIfNeeded
      Then 應寫入 1 筆日誌

    Scenario: 相同回合重複呼叫，不重複寫入
      Given 遊戲處於第 2 回合 reveal 階段
      When 連續兩次呼叫 appendRevealSummaryIfNeeded
      Then 日誌總數應為 1

    Scenario: 新回合觸發，再次寫入
      Given 第 1 回合 reveal 摘要已寫入
      When 以第 2 回合 reveal 狀態呼叫 appendRevealSummaryIfNeeded
      Then 日誌總數應為 2

    Scenario: 非 reveal 階段呼叫，不寫入
      Given 遊戲處於 action 階段
      When 呼叫 appendRevealSummaryIfNeeded
      Then 日誌總數應為 0

    Scenario: 缺少 roundResult，不寫入
      Given 遊戲處於 reveal 階段但 roundResult 為 nil
      When 呼叫 appendRevealSummaryIfNeeded
      Then 日誌總數應為 0

    Scenario: 摘要日誌包含回合編號
      Given 遊戲處於第 3 回合 reveal 階段
      When 寫入摘要
      Then 日誌文字應包含「3」

    Scenario: 摘要日誌包含首腦持有者名稱
      Given roundResult 的首腦持有者為「忍者A」
      When 寫入摘要
      Then 日誌文字應包含「忍者A」

  Rule: Scoring 摘要 — 按回合去重，與 Reveal 獨立

    Scenario: 第一次進入 scoring 階段，寫入摘要
      Given 遊戲處於第 1 回合 scoring 階段且有 roundResult
      When 呼叫 appendScoringSummaryIfNeeded
      Then 應寫入 1 筆日誌

    Scenario: 相同回合重複呼叫，不重複寫入
      Given 遊戲處於第 1 回合 scoring 階段
      When 連續兩次呼叫 appendScoringSummaryIfNeeded
      Then 日誌總數應為 1

    Scenario: Reveal 與 Scoring 的去重狀態互相獨立
      Given 第 1 回合 reveal 摘要已寫入
      When 以第 1 回合 scoring 狀態呼叫 appendScoringSummaryIfNeeded
      Then 日誌總數應為 2（兩筆各自獨立）

  Rule: Finished 摘要 — 按（回合 + 勝利者組合）去重

    Scenario: 第一次進入 finished 階段，寫入摘要
      Given 遊戲結束，勝利者為 p1，第 3 回合
      When 呼叫 appendFinishedSummaryIfNeeded
      Then 應寫入 1 筆日誌

    Scenario: 相同回合與勝利者重複呼叫，不重複寫入
      Given 遊戲結束，勝利者為 p1，第 3 回合
      When 連續兩次呼叫 appendFinishedSummaryIfNeeded
      Then 日誌總數應為 1

    Scenario: 勝利者清單改變，重新寫入
      Given 第一次以勝利者 p1 寫入
      When 以勝利者 p2 再次呼叫
      Then 日誌總數應為 2

    Scenario: finalWinners 為空，顯示資料同步中訊息
      Given 遊戲結束但 finalWinners 為空陣列
      When 呼叫 appendFinishedSummaryIfNeeded
      Then 日誌文字應包含「同步中」

    Scenario: 非 finished 階段呼叫，不寫入
      Given 遊戲處於 scoring 階段
      When 呼叫 appendFinishedSummaryIfNeeded
      Then 日誌總數應為 0

  Rule: reset — 清除所有去重狀態

    Scenario: reset 後，相同回合的 reveal 摘要可再次寫入
      Given 第 1 回合 reveal 摘要已寫入
      When 呼叫 reset
      And 再次以第 1 回合 reveal 狀態呼叫 appendRevealSummaryIfNeeded
      Then 日誌應再次寫入（共寫入 1 筆）

    Scenario: reset 後，scoring 去重狀態清除
      Given 第 1 回合 scoring 摘要已寫入
      When 呼叫 reset
      And 再次以第 1 回合 scoring 狀態呼叫
      Then 日誌應再次寫入

    Scenario: reset 後，finished 去重狀態清除
      Given finished 摘要已寫入
      When 呼叫 reset
      And 再次以相同勝利者呼叫 appendFinishedSummaryIfNeeded
      Then 日誌應再次寫入
