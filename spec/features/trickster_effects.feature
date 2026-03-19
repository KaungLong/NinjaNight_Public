# 騙徒效果（6 種）
# 純邏輯層測試（已覆蓋）：
#   TricksterEffectTests — 6 種效果的發動決策（buildTricksterResult 純同步輸出）
#   覆蓋 Scenarios：百變者效果設定、掘墓人效果設定、搗蛋鬼揭示資訊、
#                   靈魂商販揭示資訊、竊賊自揭、裁判擊殺無視反制
# 整合測試範疇（async Firebase，未涵蓋）：
#   - 掘墓人：查看棄牌堆並選牌、立即使用主動牌插入佇列、棄牌堆不含掘墓人牌本身
#   - 搗蛋鬼：選擇公開後全玩家可見（Firebase 寫入）
#   - 靈魂商販：選擇交換榮譽標記（multi-step Firebase 互動）
# 對應實作：TricksterExecutor.swift

Feature: 騙徒牌效果
  騙徒牌依編號（1-6）發動不同的特殊效果。
  編號決定效果，每種效果有其獨特的互動流程。

  Background:
    Given 當前遊戲處於行動階段的「騙徒」子階段

  Rule: 1 號 — 百變者（Shapeshifter）：交換兩位玩家的流派牌

    Scenario: 百變者查看兩位玩家的流派牌後，可選擇交換
      Given 玩家 actor 持有 1 號騙徒（百變者）
      And 玩家 target1 是蓮花派 2 號
      And 玩家 target2 是仙鶴派 3 號
      When actor 打出百變者指定 target1 和 target2
      Then 系統應揭示 target1 和 target2 的流派牌給 actor
      And 進入等待 actor 決定是否交換的互動狀態

    Scenario: 百變者選擇交換流派牌，兩位玩家拿到對方的牌但無法查看
      Given actor 打出百變者並查看了 target1 和 target2 的流派牌
      When actor 選擇執行交換
      Then target1 和 target2 的流派牌應互換
      And target1 和 target2 無法查看自己新拿到的流派牌

    Scenario: 百變者選擇不交換，流派牌維持原狀
      Given actor 打出百變者並查看了 target1 和 target2 的流派牌
      When actor 選擇不交換
      Then 兩位玩家的流派牌應維持原狀

  Rule: 2 號 — 掘墓人（Gravedigger）：從棄牌堆拿取一張牌

    Scenario: 掘墓人查看棄牌堆的兩張牌並選擇拿取其中一張
      Given 玩家 actor 持有 2 號騙徒（掘墓人）
      And 棄牌堆中有密探和盲眼刺客
      When actor 打出掘墓人
      Then 系統應揭示棄牌堆中的兩張牌給 actor
      And actor 可選擇拿取其中一張

    Scenario: 掘墓人選擇立即使用主動牌，插入執行佇列最前端
      Given actor 從棄牌堆拿到了盲眼刺客
      When actor 選擇立即使用
      Then 盲眼刺客應插入當前執行佇列最前端
      And 依盲眼刺客的規則執行效果

    Scenario: 掘墓人取得被動牌或反制牌，只能保留
      Given actor 從棄牌堆拿到了首腦牌
      Then 首腦牌只能保留在 actor 手中
      And 不可立即使用

    Scenario: 掘墓人的棄牌堆不包含掘墓人牌本身
      Given 棄牌堆中有其他騙徒牌和掘墓人牌
      When actor 打出掘墓人查看棄牌堆
      Then 掘墓人牌不應出現在可選清單中

  Rule: 3 號 — 搗蛋鬼（Troublemaker）：查看流派牌並可選擇公開

    Scenario: 搗蛋鬼查看目標的流派牌，結果僅 actor 可見
      Given 玩家 actor 持有 3 號騙徒（搗蛋鬼）
      And 玩家 target 是蓮花派 1 號
      When actor 打出搗蛋鬼指定 target
      Then 系統應揭示 target 的流派牌給 actor（私密）
      And 進入等待 actor 決定是否公開的互動狀態

    Scenario: 搗蛋鬼選擇公開，所有玩家皆可看到目標的流派牌
      Given actor 查看了 target 的流派牌
      When actor 選擇公開
      Then target 的流派牌應揭示給所有玩家

    Scenario: 搗蛋鬼選擇不公開，流派牌保持私密
      Given actor 查看了 target 的流派牌
      When actor 選擇不公開
      Then 僅 actor 知道 target 的流派牌

  Rule: 4 號 — 靈魂商販（SoulTrader）：查看後可選擇交換榮譽標記

    Scenario: 靈魂商販查看目標的所有榮譽標記或流派牌
      Given 玩家 actor 持有 4 號騙徒（靈魂商販）
      And 玩家 target 持有數枚榮譽標記
      When actor 打出靈魂商販指定 target
      Then 系統應揭示 target 的榮譽標記或流派牌給 actor

    Scenario: 靈魂商販選擇交換榮譽標記，雙方各自選擇要交出的標記
      Given actor 查看了 target 的資訊並選擇交換榮譽標記
      When actor 選擇要交出的標記，target 選擇要交出的標記
      Then 雙方各獲得對方選定的標記

  Rule: 5 號 — 竊賊（Thief）：揭示自己的流派牌並拿取標記

    Scenario: 竊賊揭示自己的流派牌，並從榮譽標記較多的玩家拿取一枚
      Given 玩家 actor 持有 5 號騙徒（竊賊）
      And 玩家 target 持有的榮譽標記數量多於 actor
      When actor 打出竊賊指定 target
      Then actor 的流派牌應公開給所有玩家
      And actor 應拿取 target 指定的一枚榮譽標記

    Scenario: 竊賊找不到榮譽標記比自己多的目標，效果不發動
      Given 玩家 actor 持有 5 號騙徒（竊賊）
      And 場上沒有任何玩家持有比 actor 更多的榮譽標記
      When actor 打出竊賊
      Then actor 的流派牌應公開
      And 不發動拿取標記的效果

  Rule: 6 號 — 裁判（Judge）：揭示流派牌並直接擊殺，無視反制

    Scenario: 裁判揭示自己的流派牌並擊殺目標，不觸發反制判定
      Given 玩家 actor 持有 6 號騙徒（裁判）
      And 玩家 target 持有還施僧
      When actor 打出裁判指定 target
      Then actor 的流派牌應公開給所有玩家
      And target 應直接死亡
      And 還施僧不發動
      And 本次攻擊未被反制
