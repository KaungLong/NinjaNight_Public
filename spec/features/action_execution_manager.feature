# 行動執行佇列管理
# 純邏輯層測試：
#   ActionExecutionManagerTests — 執行佇列收集、排序、推進、死亡跳過（19 cases）
# 注意：Firebase syncService 呼叫透過 MockGameSyncService 驗證；
#       實際多玩家並發寫入屬整合測試範疇

Feature: 行動執行佇列管理
  ActionExecutionManager 負責在行動階段收集玩家提交、
  建立執行佇列、依序推進執行，並在佇列耗盡時轉換子階段。

  Background:
    Given 遊戲處於行動階段
    And 存在 syncService 與 allPlayers 注入

  Rule: startExecution — 收集提交並建立佇列

    Scenario: submission cache 為空，直接推進至下一子階段
      Given submissionCache 沒有任何提交
      When startExecution(for: .spy) 被呼叫
      Then 應呼叫 advanceToNextSubPhase
      And Firebase 執行佇列應清空（寫入 nil）

    Scenario: cache 中有匹配子階段的牌，建立 timeline 並寫入佇列
      Given p1 的 submissionCache 有 spy 牌
      When startExecution(for: .spy) 被呼叫
      Then Firebase timeline 應包含此牌的執行記錄
      And 玩家的 Firebase 提交應被清除

    Scenario: cache 中的牌型不匹配當前子階段，視為空
      Given p1 的 submissionCache 有 hermit 牌（非 spy）
      When startExecution(for: .spy) 被呼叫
      Then 佇列為空，推進至下一子階段

    Scenario: submissionCache 中有 skipped 提交，不收入佇列
      Given p1 的提交為 skipped
      When startExecution(for: .spy) 被呼叫
      Then 佇列不包含 p1 的牌

    Scenario: 收集牌後移除玩家手牌中的對應牌
      Given p1 手中有 spy 牌
      When startExecution(for: .spy) 收集此牌
      Then 應呼叫 updatePlayerHand 移除該牌

    Scenario: 多張牌按編號排序，編號最小的最先執行
      Given p1 有 spy#3，p2 有 spy#1
      When startExecution(for: .spy)
      Then 佇列第一張應為 spy#1

  Rule: startExecution — 無 handler 時進入目標選擇

    Scenario: 第一張牌沒有對應 handler，進入目標選擇狀態
      Given 無 stubbedSubPhaseHandler
      And p1 有 spy 牌
      When startExecution(for: .spy)
      Then 應進入目標選擇狀態（step = .execution，requiring = p1）

  Rule: advanceToNextCard — 佇列推進

    Scenario: 下一張牌的玩家已死亡，跳過並記錄 log
      Given 佇列中下一張牌屬於已死亡的 p2
      When advanceToNextCard 被呼叫
      Then 應記錄 cardSkipped log
      And 自動繼續推進

    Scenario: 佇列已全部執行完畢，推進至下一子階段
      Given 佇列為空或全部執行完
      When advanceToNextCard 被呼叫
      Then 應呼叫 advanceToNextSubPhase

    Scenario: 上忍（jonin）是最後一個子階段，執行完後進入 reveal 階段
      Given 當前子階段為 jonin
      And 佇列執行完畢
      When advanceToNextCard 被呼叫
      Then 應觸發 reveal 階段轉換

  Rule: 佇列插入與更新

    Scenario: enqueueImmediateExecutionCardAfterCurrent 防重入：同牌不插入兩次
      Given 掘墓人卡已在佇列中
      When 再次呼叫 enqueueImmediateExecutionCardAfterCurrent 插入相同牌
      Then 佇列中不應有重複條目

    Scenario: updateQueueEntry 依 CurrentExecution 找到對應條目並更新狀態
      Given 佇列中有一筆 pending 執行項目
      When updateQueueEntry 更新其 status 為 completed
      Then Firebase 佇列應反映更新後的狀態
