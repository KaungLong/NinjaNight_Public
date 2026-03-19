# 榮譽標記系統
# 純邏輯層測試（已覆蓋）：
#   ServiceIntegrationTests — 標記池初始化、抽取、分數定義、玩家持有邏輯
#   FinalVictoryPolicyTests — 最終勝利判定 Rule（多人達標、同分比標記數、並列獲勝）
# 整合測試範疇（async Firebase，未涵蓋）：
#   - 標記可見性規則（其他玩家看數量但不知分數）屬 Firebase 規則層

Feature: 榮譽標記系統
  榮譽標記是忍者之夜的得分貨幣。
  每局獲勝陣營的存活玩家各得 1 枚隨機標記。
  任一玩家總分達 10 分時遊戲結束，該玩家為最終勝利者。

  Rule: 標記池初始化

    Scenario: 遊戲開始時標記池應有 30 枚標記
      When 初始化榮譽標記池
      Then 標記池中應有 30 枚標記
      And 標記池不應為空

    Scenario: 依序抽取標記，每次減少 1 枚
      Given 已初始化榮譽標記池（30 枚）
      When 從標記池抽取 1 枚
      Then 標記池應剩 29 枚
      And 取得的標記分數應在 2 到 4 分之間

    Scenario: 抽取全部 30 枚後標記池為空
      Given 已初始化榮譽標記池（30 枚）
      When 連續抽取直到標記池為空
      Then 共應抽取 30 枚
      And 標記池應為空
      And 再次抽取應回傳 nil

  Rule: 標記分數定義

    Scenario Outline: 各分數標記的 rawValue 正確
      Given 建立一枚 <分數> 分的榮譽標記
      Then 該標記的 rawValue 應為 <分數>

      Examples:
        | 分數 |
        | 2    |
        | 3    |
        | 4    |

  Rule: 玩家持有的榮譽標記

    Scenario: 玩家初始持有 0 枚標記、0 分
      When 建立玩家的榮譽標記集合
      Then 標記數量應為 0
      And 總分應為 0
      And 未達到勝利條件

    Scenario: 累積三枚標記，總分正確
      Given 玩家已持有榮譽標記集合
      When 依序加入 2 分、3 分、4 分的標記
      Then 標記數量應為 3
      And 總分應為 9

    Scenario: 總分達 10 分或以上，觸發勝利條件
      Given 玩家已持有榮譽標記集合
      When 依序加入 4 分、4 分、3 分的標記（共 11 分）
      Then 總分應為 11
      And 應觸發勝利條件

    Scenario: 移除指定標記，總分同步更新
      Given 玩家已持有 2 分和 3 分的標記
      When 移除 2 分的那枚標記
      Then 標記數量應為 1
      And 總分應為 3
      And 被移除的標記 id 應正確

  Rule: 最終勝利判定（多人達標時）

    Scenario: 單一玩家總分 ≥ 10，該玩家獲勝
      Given 玩家 A 總分為 10 分
      And 其他玩家總分皆低於 10 分
      When 進行最終勝利判定
      Then 玩家 A 為最終勝利者

    Scenario: 多人同時達標，分數較高者獲勝
      Given 玩家 A 總分為 11 分（3 枚）
      And 玩家 B 總分為 10 分（4 枚）
      When 進行最終勝利判定
      Then 玩家 A 為最終勝利者（分數較高）

    Scenario: 分數相同，標記數較少者獲勝
      Given 玩家 A 總分為 10 分（2 枚）
      And 玩家 B 總分為 10 分（4 枚）
      When 進行最終勝利判定
      Then 玩家 A 為最終勝利者（標記數較少）

    Scenario: 分數與標記數皆相同，雙方同時獲勝
      Given 玩家 A 總分為 10 分（3 枚）
      And 玩家 B 總分為 10 分（3 枚）
      When 進行最終勝利判定
      Then 玩家 A 與玩家 B 同時獲勝
