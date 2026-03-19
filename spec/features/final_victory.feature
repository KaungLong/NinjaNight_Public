# 最終勝利判定
# 純邏輯層測試（已完整覆蓋）：
#   FinalVictoryPolicyTests — determineWinners 涵蓋全部 Scenario（10 tests）
# 對應實作：FinalVictoryPolicy.determineWinners（Domain/Engine/FinalVictoryPolicy.swift）
#   生產路徑：ScoringHandler.calculateRoundScoring → FinalVictoryPolicy.determineWinners
# 注意：榮譽標記可見性（最後一條 Rule）屬 UI / Firebase 規則層，非純邏輯測試範疇

Feature: 最終勝利判定
  每局結算階段發放榮譽標記後，檢查是否有玩家總分達到 10 分。
  若有，進入最終勝利判定；若多人同時達標，依分數 → 標記數 → 並列的優先順序比較。

  Rule: 觸發條件 — 任一玩家總分 ≥ 10 分

    Scenario: 無人達到 10 分，遊戲繼續下一局
      Given 所有玩家的榮譽標記總分皆低於 10 分
      When 結算階段完成發放標記後
      Then 遊戲應繼續進行下一局
      And 不進入最終勝利判定

    Scenario: 單一玩家達到恰好 10 分，觸發最終勝利判定
      Given 玩家 A 的榮譽標記總分為 10 分
      And 其他玩家的總分皆低於 10 分
      When 結算階段完成發放標記後
      Then 應觸發最終勝利判定
      And 玩家 A 為最終勝利者

    Scenario: 單一玩家達到超過 10 分，觸發最終勝利判定
      Given 玩家 A 的榮譽標記總分為 13 分
      And 其他玩家的總分皆低於 10 分
      When 結算階段完成發放標記後
      Then 應觸發最終勝利判定
      And 玩家 A 為最終勝利者

  Rule: 多人達標 — 依分數比較

    Scenario: 多人同時達標，分數最高者獲勝
      Given 玩家 A 的榮譽標記總分為 11 分（3 枚）
      And 玩家 B 的榮譽標記總分為 10 分（4 枚）
      And 其他玩家的總分皆低於 10 分
      When 進行最終勝利判定
      Then 玩家 A 為最終勝利者（分數 11 > 10）

    Scenario: 三人達標，分數最高的唯一一人獲勝
      Given 玩家 A 的榮譽標記總分為 12 分
      And 玩家 B 的榮譽標記總分為 11 分
      And 玩家 C 的榮譽標記總分為 10 分
      When 進行最終勝利判定
      Then 玩家 A 為最終勝利者

  Rule: 分數相同 — 依標記數量比較（數量少者勝）

    Scenario: 分數相同，標記數較少者獲勝
      Given 玩家 A 的榮譽標記總分為 10 分（2 枚）
      And 玩家 B 的榮譽標記總分為 10 分（4 枚）
      When 進行最終勝利判定
      Then 玩家 A 為最終勝利者（標記數 2 < 4）

    Scenario: 分數相同，標記數反而較多者不獲勝
      Given 玩家 A 的榮譽標記總分為 10 分（5 枚）
      And 玩家 B 的榮譽標記總分為 10 分（3 枚）
      When 進行最終勝利判定
      Then 玩家 B 為最終勝利者

  Rule: 分數與標記數皆相同 — 並列獲勝

    Scenario: 分數和標記數完全相同，雙方同時獲勝
      Given 玩家 A 的榮譽標記總分為 10 分（3 枚）
      And 玩家 B 的榮譽標記總分為 10 分（3 枚）
      And 其他玩家的總分皆低於 10 分
      When 進行最終勝利判定
      Then 玩家 A 與玩家 B 同時獲勝

    Scenario: 三人達標且分數、標記數皆相同，三人同時獲勝
      Given 玩家 A、B、C 的榮譽標記總分皆為 10 分（2 枚）
      When 進行最終勝利判定
      Then 玩家 A、B、C 同時獲勝

  Rule: 榮譽標記分數對持有者之外不公開

    Scenario: 所有玩家可見榮譽標記數量，但分數只有自己知道
      Given 玩家 A 持有 3 枚榮譽標記（分別為 2、3、4 分）
      Then 其他玩家應能看到 A 持有 3 枚標記
      And 其他玩家不應知道這 3 枚標記的個別分數
      And 玩家 A 自己可知道各枚標記的分數
