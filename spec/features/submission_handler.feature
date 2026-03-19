# 提交路由守衛邏輯
# 純邏輯層測試：
#   SubmissionHandlerTests — handleSubmission 的 guard / routing / progress 更新（13 cases）
# 注意：實際 Firebase 寫入（clearSubmission / updateProgress）由 MockGameSyncService 驗證呼叫記錄；
#       完整跨玩家 Firebase 同步屬整合測試範疇

Feature: 提交路由守衛邏輯
  SubmissionHandler 收到玩家提交後，依序通過三道守衛，
  再路由至對應的處理邏輯並更新 progress。

  Background:
    Given 遊戲處於輪抽階段
    And required 玩家為 p1 與 p2

  Rule: 重複提交守衛 — 已完成玩家跳過

    Scenario: 已完成玩家再次提交，清除提交並跳過
      Given p1 已在 completed 名單中
      When p1 提交輪抽選牌
      Then 應清除 p1 的 Firebase 提交
      And 不應更新 progress

    Scenario: 輪抽階段例外 — 已完成玩家的 draftSelection 仍應緩存
      Given p1 已在 completed 名單中
      And 當前階段為 drafting
      When p1 提交 draftSelection
      Then submissionCache 中應保留 p1 的提交

  Rule: 過期確認守衛 — 非有效確認階段的 confirmation 被清除

    Scenario: 輪抽階段收到 confirmation，視為過期並清除
      Given 當前階段為 drafting
      When p1 提交 confirmation
      Then 應清除 p1 的 Firebase 提交
      And 不應更新 progress

    Scenario: reveal 階段的 confirmation 不為過期，正常更新 progress
      Given 當前階段為 reveal
      When p1 提交 confirmation
      Then 應更新 progress 並將 p1 標記為已完成

    Scenario: factionReveal 階段的 confirmation 正常處理
      Given 當前階段為 factionReveal
      When p1 提交 confirmation
      Then 應更新 progress 並將 p1 標記為已完成

    Scenario: scoring 階段的 confirmation 正常處理
      Given 當前階段為 scoring
      When p1 提交 confirmation
      Then 應更新 progress 並將 p1 標記為已完成

  Rule: 非 required 玩家守衛

    Scenario: 不在 required 名單的玩家提交，清除並跳過
      Given required 名單只有 p2
      When p1 提交輪抽選牌
      Then 應清除 p1 的 Firebase 提交
      And 不應更新 progress
      And submissionCache 中不應有 p1 的提交

  Rule: 一般路由 — 緩存與 progress 更新

    Scenario: 有效玩家提交，緩存至 submissionCache
      Given p1 尚未完成
      When p1 提交 draftSelection
      Then submissionCache 中應有 p1 的提交
      And 提交類型應為 draftSelection

    Scenario: 有效玩家提交，progress 應更新並標記完成
      Given p1 尚未完成
      When p1 提交 draftSelection
      Then progress.completed 應包含 p1

    Scenario: 兩位玩家依序提交，各自觸發 progress 更新
      Given p1 與 p2 均尚未完成
      When p1 提交後 p2 提交
      Then progress 應更新兩次
      And 最終 completed 應包含 p2

  Rule: action.execution confirmation

    Scenario: execution 步驟收到 confirmation，更新 progress 並清除提交
      Given 當前階段為 action，step 為 execution
      When p1 提交 confirmation
      Then progress.completed 應包含 p1
      And 應清除 p1 的 Firebase 提交
