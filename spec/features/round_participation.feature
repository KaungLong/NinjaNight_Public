# 回合參與狀態
# 對應測試：RoundParticipationPolicyTests

Feature: 回合參與狀態管理
  當玩家被「傀儡操控」效果接管後，會依序經歷以下狀態轉換：
  mockControlled（被接管）→ isolatedThisRound（本回合隔離）→ rejoinNextRound（下回合重入）→ active（恢復正常）

  在隔離期間，玩家可能重連並進入 spectating（觀戰）狀態，但下回合轉換規則不變。

  Rule: 基本狀態轉換 — 接管後三回合恢復

    Scenario: 被接管玩家在下一回合進入隔離
      Given 玩家 p1 被接管（隔離剩餘 1 回合）
      When 進入下一回合
      Then 玩家 p1 的狀態應為「隔離中」

    Scenario: 隔離中的玩家在下一回合進入可重入狀態
      Given 玩家 p1 正在隔離中
      When 進入下一回合
      Then 玩家 p1 的狀態應為「下回合可重入」

    Scenario: 可重入狀態的玩家在下一回合完全恢復
      Given 玩家 p1 處於「下回合可重入」狀態
      When 進入下一回合
      Then 玩家 p1 的狀態應為「正常參與」

  Rule: 多回合隔離（isolationRoundsRemaining > 1）

    Scenario: 設定 2 回合隔離，應持續隔離兩個回合
      Given 玩家 p2 被接管且設定隔離 2 回合
      When 進入下一回合
      Then 玩家 p2 的狀態應為「隔離中」（剩餘 2 回合）

      When 再進入下一回合
      Then 玩家 p2 的狀態應為「隔離中」（剩餘 1 回合）

      When 再進入下一回合
      Then 玩家 p2 的狀態應為「下回合可重入」

      When 再進入下一回合
      Then 玩家 p2 的狀態應為「正常參與」

  Rule: 隔離期間重連 — 觀戰後仍正常轉換

    Scenario: 隔離中玩家重連後進入觀戰，下回合仍依規則轉換為可重入
      Given 玩家 p4 正在隔離中
      And 玩家 p4 在隔離期間重連（進入觀戰狀態）
      When 進入下一回合
      Then 玩家 p4 的狀態應為「下回合可重入」

  Rule: 同回合多名玩家被接管

    Scenario: 同回合 3 人被接管，下回合全部進入隔離
      Given 玩家 p2、p4、p6 皆被接管（隔離剩餘 1 回合）
      When 進入下一回合
      Then 玩家 p2 的狀態應為「隔離中」
      And 玩家 p4 的狀態應為「隔離中」
      And 玩家 p6 的狀態應為「隔離中」

  Rule: 觀察者旗標 — isObserverOnly

    Scenario: 被接管的玩家（真實玩家視角）視為觀察者
      Given 玩家 p1 的狀態為「被接管」
      When 判斷 p1（非傀儡玩家身份）是否為觀察者
      Then 應回傳「是觀察者」

    Scenario: 被接管的傀儡玩家本身不是觀察者
      Given 玩家 p1 的狀態為「被接管」
      When 判斷 p1（傀儡玩家身份）是否為觀察者
      Then 應回傳「不是觀察者」

  Rule: 回合參與資格

    Scenario Outline: 各狀態的回合參與資格
      Given 玩家的狀態為 <狀態>
      When 判斷是否為本回合參與者
      Then 結果應為 <參與資格>

      Examples:
        | 狀態         | 參與資格 |
        | 正常參與     | 是       |
        | 下回合可重入 | 是       |
        | 被接管       | 是       |
        | 隔離中       | 否       |
        | 觀戰         | 否       |

  Rule: 狀態完整性不變量

    Scenario: 11 人 300 回合壓力測試，所有狀態轉換皆合法
      Given 有 11 位玩家，初始皆為「正常參與」狀態
      When 執行 300 回合的隨機接管與重連模擬
      Then 每回合結束後所有玩家皆有明確狀態
      And isolationRoundsRemaining 不應出現負數
      And active 和 rejoinNextRound 狀態的 isolationRoundsRemaining 應為 0
      And 隔離中與觀戰狀態的玩家不應參與回合
