# Presence 事件評估邏輯
# 純邏輯層測試（已完整覆蓋）：
#   PresenceEventHandlerTests — evaluateConnectivityLogs / evaluateHostFailover /
#                               evaluateTakeoverCandidates / reset
# 整合測試範疇（async Firebase，未涵蓋）：
#   - attemptHostFailover（實際寫入 Firebase 的接班動作）仍留在 GameViewModel

Feature: Presence 事件評估邏輯
  Host 持續觀察所有玩家的 Presence 連線狀態，依變化：
  1. 產生連線日誌（非 Host 不產生）
  2. 評估是否需要接任 Host（Host 長時間離線時）
  3. 評估是否需要接管離線玩家（顯示接管 Alert）

  Rule: 連線日誌 — 僅 Host 產生

    Scenario: 非 Host 玩家不產生連線日誌
      Given 本地玩家不是 Host
      When 玩家 p2 的連線狀態改變
      Then 應回傳空的日誌列表

    Scenario: 第一次呼叫只建立基準，不產生日誌
      Given 本地玩家是 Host
      When 第一次以 p2 已連線的狀態呼叫
      Then 應回傳空的日誌列表（建立基準）

    Scenario: Host 偵測到玩家斷線，產生日誌
      Given 基準已建立：p2（Alice）已連線
      When p2 的狀態變為斷線
      Then 應產生 1 筆包含「Alice」的日誌

    Scenario: Host 偵測到玩家重連，產生日誌
      Given 基準已建立：p2 斷線
      When p2 的狀態變為已連線
      Then 應產生 1 筆日誌

    Scenario: 連線狀態無變化，不產生日誌
      Given 基準已建立：p2 已連線
      When p2 的狀態仍為已連線
      Then 應回傳空的日誌列表

    Scenario: 本地玩家自身的連線變化不產生日誌
      Given 本地玩家為 p1（Host）
      When p1 自己的連線狀態改變
      Then 應回傳空的日誌列表

    Scenario: Mock 玩家（ID 含 mock_ 前綴）的連線變化不產生日誌
      Given 存在 mock_p2 玩家
      When mock_p2 的連線狀態改變
      Then 應回傳空的日誌列表

  Rule: Host 接班評估 — evaluateHostFailover

    Scenario: 本地玩家已是 Host，不啟動接班
      Given 本地玩家 p1 已是 Host（activeHostId = p1）
      When 評估 Host 接班
      Then 應回傳 nil

    Scenario: 現任 Host 仍在線，不啟動接班
      Given 現任 Host（host）已連線
      When 評估 Host 接班
      Then 應回傳 nil

    Scenario: Host 離線時間未超過門檻，不啟動接班
      Given 現任 Host 離線 5 秒（低於門檻 22 秒）
      When 評估 Host 接班
      Then 應回傳 nil

    Scenario: 本地玩家為 Mock 玩家，不啟動接班
      Given 本地玩家 ID 含 mock_ 前綴
      When 評估 Host 接班
      Then 應回傳 nil

    Scenario: Host 離線超過門檻且本地玩家為候選人，回傳接班評估
      Given 現任 Host（zhost）離線 60 秒
      And 本地玩家 p1 是連線中的第一位候選人（字母序最小）
      When 評估 Host 接班
      Then 應回傳 HostFailoverEvaluation，oldHostId 為「zhost」，newHostId 為「p1」

    Scenario: 接班冷卻中，不重複觸發
      Given 上一次接班嘗試剛完成（markFailoverAttempt 已呼叫）
      When 立即再次評估 Host 接班
      Then 應回傳 nil（冷卻限流）

  Rule: 離線玩家接管評估 — evaluateTakeoverCandidates

    Scenario: 非 Host 不評估接管，回傳空結果
      Given 本地玩家不是 Host
      When 評估接管候選
      Then showAlert 應為 nil，clearCurrentAlert 應為 false

    Scenario: 玩家離線超過門檻，顯示接管 Alert
      Given 玩家 p2（Alice）離線 60 秒（超過門檻 15 秒）
      And p2 參與狀態為 active
      When 評估接管候選
      Then showAlert 應指向 p2，displayName 為「Alice」

    Scenario: 玩家離線時間未超過門檻，不顯示 Alert
      Given 玩家 p2 離線 3 秒
      When 評估接管候選
      Then showAlert 應為 nil

    Scenario: 玩家重連後，從已拒絕接管集合移除
      Given p2 曾被放入 dismissedTakeoverPromptPlayerIds
      When p2 的狀態變為已連線
      Then reconnectedPlayers 應包含 p2

    Scenario: 隔離中玩家重連，標記切換為觀戰
      Given p2 的參與狀態為 isolatedThisRound
      When p2 的狀態變為已連線
      Then isolatedPlayersToSpectating 應包含 p2

    Scenario: 已顯示 Alert 的玩家重連，清除 Alert
      Given disconnectedTakeoverAlertPlayerId 為 p2
      When p2 的狀態變為已連線
      Then clearCurrentAlert 應為 true

    Scenario: Mock 玩家不觸發接管評估
      Given 存在 mock_p2 玩家，離線 60 秒
      When 評估接管候選
      Then showAlert 應為 nil

    Scenario: 已接管中的玩家不重複觸發接管
      Given p2 已在 temporarilyMockControlledPlayerIds 中
      When p2 離線 60 秒
      Then showAlert 應為 nil

  Rule: reset — 清除所有內部快照

    Scenario: reset 後，連線快照清除，下一次呼叫重建基準
      Given 連線快照已建立
      When 呼叫 reset
      And 以 p2 斷線狀態呼叫 evaluateConnectivityLogs
      Then 應回傳空的日誌（重新建立基準）

    Scenario: reset 後，接班時間戳清除
      Given markFailoverAttempt 已呼叫（lastHostFailoverAttemptAt 不為 nil）
      When 呼叫 reset
      Then lastHostFailoverAttemptAt 應為 nil
