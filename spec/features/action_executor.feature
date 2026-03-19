# 行動執行器（密探 / 隱士 / 盲眼刺客）
# 純邏輯層測試：
#   ActionExecutorTests — executeSpy / executeHermit / executeAssassin（20 cases）
# 注意：executeSpy / executeHermit 的結果透過 revealedInfo 回傳給 Host；
#       實際 Firebase 寫入（updateRevealedInfo）屬整合測試範疇

Feature: 行動執行器
  ActionExecutor 負責執行單張忍者牌的效果，
  回傳 ActionResult 供後續 Host 邏輯使用。

  Background:
    Given 已注入 PhaseContext（含 MockGameSyncService）
    And syncService 有 stubbedPlayerFactions 與 stubbedPlayerHands 資料

  Rule: 密探（Spy）— 查看目標流派牌

    Scenario: executeSpy 回傳含正確 targetId 的 revealedInfo
      Given target 的流派牌為 lotus#2
      When executeSpy(targetId: "target") 執行
      Then result.revealedInfo.targetId 應為 "target"

    Scenario: executeSpy 的 factionCard 與 stub 一致
      Given target 的流派牌為 crane#3
      When executeSpy 執行
      Then result.revealedInfo.factionCard 應為 crane#3

    Scenario: executeSpy 不揭示忍者牌（ninjaCard 為 nil）
      When executeSpy 執行
      Then result.revealedInfo.ninjaCard 應為 nil

    Scenario: executeSpy success = true
      When executeSpy 執行
      Then result.success 應為 true

    Scenario: executeSpy 無 pendingInteraction
      When executeSpy 執行
      Then result.pendingInteraction 應為 nil

  Rule: 隱士（Hermit）— 查看目標流派牌與一張手牌

    Scenario: executeHermit 回傳含目標流派牌的 revealedInfo
      Given target 的流派牌為 lotus#1
      When executeHermit 執行
      Then result.revealedInfo.factionCard.faction 應為 lotus

    Scenario: 目標手牌為空，ninjaCard 為 nil
      Given target 手牌為空
      When executeHermit 執行
      Then result.revealedInfo.ninjaCard 應為 nil

    Scenario: 目標手牌有一張，揭示該張牌
      Given target 手牌含 blindAssassin#3
      When executeHermit 執行
      Then result.revealedInfo.ninjaCard 應為 blindAssassin#3

    Scenario: 目標手牌有多張，揭示其中一張（非 nil，且屬於手牌）
      Given target 手牌含 spy#1 / jonin#4 / hermit#2 三張
      When executeHermit 執行
      Then result.revealedInfo.ninjaCard 不為 nil
      And 揭示的牌應屬於 target 手牌

    Scenario: executeHermit success = true
      When executeHermit 執行
      Then result.success 應為 true

  Rule: 盲眼刺客（BlindAssassin）— 進入等待反制狀態

    Scenario: 目標有殉道者，hasCounterCards 標記為 true
      Given target 手牌含 martyr
      When executeAssassin 執行
      Then result.pendingInteraction.data["hasCounterCards"] 應為 "true"

    Scenario: 目標只有非反制牌，hasCounterCards 為 false
      Given target 手牌含 spy（非反制牌）
      When executeAssassin 執行
      Then result.pendingInteraction.data["hasCounterCards"] 應為 "false"

    Scenario: 目標手牌為空，hasCounterCards 為 false
      Given target 手牌為空
      When executeAssassin 執行
      Then result.pendingInteraction.data["hasCounterCards"] 應為 "false"

    Scenario: 目標有還施僧，也算有反制牌
      Given target 手牌含 reflector
      When executeAssassin 執行
      Then result.pendingInteraction.data["hasCounterCards"] 應為 "true"

    Scenario: pendingInteraction.type 為 counterAttack
      When executeAssassin 執行
      Then result.pendingInteraction.type 應為 counterAttack

    Scenario: pendingInteraction.fromPlayerId 為攻擊者，toPlayerId 為目標
      When executeAssassin(playerId: "actor", targetId: "target") 執行
      Then fromPlayerId 應為 "actor"
      And toPlayerId 應為 "target"

    Scenario: pendingInteraction 含 attackerCardType 與 attackerCardNumber
      Given 使用的盲眼刺客牌號碼為 5
      When executeAssassin 執行
      Then data["attackerCardType"] 應為 "blindAssassin"
      And data["attackerCardNumber"] 應為 "5"

    Scenario: executeAssassin success = true
      When executeAssassin 執行
      Then result.success 應為 true

    Scenario: executeAssassin 不揭示 revealedInfo
      When executeAssassin 執行
      Then result.revealedInfo 應為 nil
