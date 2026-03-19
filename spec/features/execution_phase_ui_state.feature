# 執行子階段 UI 狀態計算
# 純邏輯層測試（已完整覆蓋）：
#   ExecutionPhaseCalculatorTests — 12 個分支全數覆蓋（ExecutionPhaseCalculator.calculate）
# 職責：依 PendingInteraction / CurrentExecution / RevealedInfo 等快照，
#       計算本地玩家在執行子階段應看到的 UI 狀態

Feature: 執行子階段 UI 狀態計算
  行動階段執行步驟中，依玩家身份（攻擊者 / 目標 / 旁觀者）
  與當前待決互動類型，計算應顯示的 UI 狀態。

  Rule: 反制判定 — 我是被攻擊目標

    Scenario: 有 counterAttack 互動且目標是我，進入 underAttack 狀態
      Given 存在 counterAttack 互動，攻擊者為 p2，目標為 p1（本地玩家）
      When 計算 UI 狀態
      Then 狀態應為 underAttack，攻擊者 ID 為 p2

    Scenario: counterAttack 目標是其他玩家，不進入 underAttack
      Given 存在 counterAttack 互動，攻擊者為 p3，目標為 p2
      When 計算 UI 狀態（本地玩家為 p1）
      Then 狀態不應為 underAttack

  Rule: 擊殺決策 — 我是攻擊者

    Scenario: 有 killDecision 互動且發起者是我，進入 killDecision 狀態
      Given 存在 killDecision 互動，發起者為 p1（本地玩家），目標為 p2
      When 計算 UI 狀態
      Then 狀態應為 killDecision，目標 ID 為 p2

  Rule: 等待他人的擊殺決策

    Scenario: killDecision 發起者是他人，進入 waitingForKillDecision 狀態
      Given 存在 killDecision 互動，發起者為 p2（名稱 Alice），目標為 p3
      When 計算 UI 狀態（本地玩家為 p1）
      Then 狀態應為 waitingForKillDecision，顯示「Alice」

    Scenario: 攻擊者 ID 找不到對應玩家，顯示「未知」
      Given 存在 killDecision 互動，發起者 ID 不存在於玩家列表中
      When 計算 UI 狀態
      Then 狀態應為 waitingForKillDecision，顯示「未知」

  Rule: 等待他人的反制決定

    Scenario: counterAttack 目標是他人，進入 waitingForCounterAttack 狀態
      Given 存在 counterAttack 互動，目標為 p3（名稱 Bob）
      When 計算 UI 狀態（本地玩家為 p1）
      Then 狀態應為 waitingForCounterAttack，顯示「Bob」

  Rule: 搗蛋鬼公開確認

    Scenario: confirmReveal 發起者是我，進入 troublemakerReveal 狀態
      Given 存在 confirmReveal 互動，發起者為 p1（本地玩家）
      When 計算 UI 狀態
      Then 狀態應為 troublemakerReveal

    Scenario: confirmReveal 發起者是他人，不進入 troublemakerReveal
      Given 存在 confirmReveal 互動，發起者為 p2
      When 計算 UI 狀態（本地玩家為 p1）
      Then 狀態不應為 troublemakerReveal

  Rule: 騙徒多步互動

    Scenario: soulTraderChoice 互動且發起者是我，進入 soulTraderInteraction 狀態
      Given 存在 soulTraderChoice 互動，發起者為 p1（本地玩家）
      When 計算 UI 狀態
      Then 狀態應為 soulTraderInteraction

    Scenario: gravediggerChoice 互動且發起者是我，進入 gravediggerInteraction 狀態
      Given 存在 gravediggerChoice 互動，發起者為 p1（本地玩家）
      When 計算 UI 狀態
      Then 狀態應為 gravediggerInteraction

    Scenario: shapeshifterConfirm 互動且發起者是我，進入 shapeshifterInteraction 狀態
      Given 存在 shapeshifterConfirm 互動，發起者為 p1（本地玩家）
      When 計算 UI 狀態
      Then 狀態應為 shapeshifterInteraction

  Rule: 選擇目標 — 輪到我出牌

    Scenario: 當前執行者是我且尚未提交目標，進入 selectingTarget 狀態
      Given 當前執行牌屬於 p1（本地玩家）
      And 本地玩家尚未提交目標
      When 計算 UI 狀態
      Then 狀態應為 selectingTarget

    Scenario: 當前執行者是我但已提交目標，不進入 selectingTarget
      Given 當前執行牌屬於 p1（本地玩家）
      And 本地玩家已提交目標
      When 計算 UI 狀態
      Then 狀態不應為 selectingTarget

  Rule: 揭示結果確認

    Scenario: 有揭示資訊、需要我的動作且確認畫面已就緒，進入 myRevealResult 狀態
      Given 存在 revealedInfo
      And needsMyAction 為 true
      And isRevealConfirmationReady 為 true
      When 計算 UI 狀態
      Then 狀態應為 myRevealResult

    Scenario: 有揭示資訊但確認畫面未就緒，進入 waitingForRevealConfirmation
      Given 存在 revealedInfo
      And needsMyAction 為 true
      And isRevealConfirmationReady 為 false
      When 計算 UI 狀態
      Then 狀態應為 waitingForRevealConfirmation

    Scenario: 有揭示資訊但不需要我的動作，進入 waitingForRevealConfirmation
      Given 存在 revealedInfo
      And needsMyAction 為 false
      When 計算 UI 狀態
      Then 狀態應為 waitingForRevealConfirmation

  Rule: 等待他人出牌

    Scenario: 當前執行者是其他玩家，進入 waitingForTargetSelection 狀態
      Given 當前執行牌屬於 p2（名稱 Charlie）
      When 計算 UI 狀態（本地玩家為 p1）
      Then 狀態應為 waitingForTargetSelection，顯示「Charlie」

  Rule: 預設等待

    Scenario: 無任何互動、執行或揭示資訊，進入 waiting 狀態
      Given 所有欄位皆為空
      When 計算 UI 狀態
      Then 狀態應為 waiting
