# 互動處理器提交守衛與路由
# 純邏輯層測試：
#   InteractionHandlerTests — guard 邏輯、data 組裝、reflector confirm、
#                              handleInteraction / clearInteraction、state queries（22 cases）
# 注意：實際 Firebase submitAction / killPlayer 呼叫透過 MockGameSyncService 驗證；
#       掘墓人非同步執行（InteractionRequestHandler.handleGravediggerExecute）屬整合測試範疇

Feature: 互動處理器提交守衛與路由
  InteractionHandler 負責將玩家的互動回應（反制牌、靈魂商販、掘墓人等）
  包裝為 GameSubmission 並提交至 Firebase，同時通知 delegate。

  Background:
    Given 已注入 MockHandlerContext 與 MockGameSyncService
    And 玩家 p1 canCurrentPlayerSubmit = true

  Rule: 守衛邏輯

    Scenario: 觀察者模式下提交，直接回傳 failure，不呼叫 syncService
      Given canCurrentPlayerSubmit = false
      And 有 counterAttack pendingInteraction
      When submitCounterResponse(.decline) 被呼叫
      Then 應回傳 failure(invalidAction)
      And syncService.submitAction 不應被呼叫

    Scenario: pendingInteraction 類型不匹配 expectedTypes，回傳 failure
      Given pendingInteraction.type = soulTraderChoice
      When submitCounterResponse(.decline) 被呼叫（期望 counterAttack）
      Then 應回傳 failure(invalidAction)

    Scenario: expectedTypes 為 nil，略過類型檢查直接提交
      Given pendingInteraction.type = soulTraderChoice
      When submitSoulTraderMyTokenSelection 被呼叫（expectedTypes=nil）
      Then 應回傳 success
      And syncService.submitAction 應被呼叫

    Scenario: syncService 為 nil，回傳 failure(syncError)
      Given context.syncService = nil
      And 有 counterAttack pendingInteraction
      When submitCounterResponse(.decline) 被呼叫
      Then 應回傳 failure(syncError)

  Rule: 提交成功路徑

    Scenario: 提交成功，submitAction 被呼叫且 type = reaction
      Given 有 counterAttack pendingInteraction
      When submitCounterResponse(.decline) 被呼叫
      Then 應回傳 success
      And submission.type 應為 reaction

    Scenario: 提交成功，delegate.didCompleteWithError(nil) 被呼叫
      When submitCounterResponse(.decline) 成功
      Then delegate.didCompleteWithError 應以 nil 呼叫

  Rule: CounterResponse data 組裝

    Scenario: .useCounter(card) — accept=true，data 含 counterType 與 cardId
      Given 有 counterAttack pendingInteraction
      When submitCounterResponse(.useCounter(martyrCard)) 被呼叫
      Then reaction.accept 應為 true
      And data["counterType"] 應為 "martyr"
      And data["cardId"] 應為 martyrCard.id

    Scenario: .decline — accept=false，data["reason"] = "declined"
      When submitCounterResponse(.decline) 被呼叫
      Then reaction.accept 應為 false
      And data["reason"] 應為 "declined"

    Scenario: .confirmDeath — accept=false，data["reason"] = "no_counter"
      When submitCounterResponse(.confirmDeath) 被呼叫
      Then reaction.accept 應為 false
      And data["reason"] 應為 "no_counter"

  Rule: submitReflectorConfirm

    Scenario: pendingInteraction 不是 reflectorNotify，回傳 failure，不殺人
      Given pendingInteraction.type = counterAttack
      When submitReflectorConfirm 被呼叫
      Then 應回傳 failure(invalidAction)
      And syncService.killPlayer 不應被呼叫

    Scenario: reflectorNotify 確認，呼叫 killPlayer(playerId)
      Given pendingInteraction.type = reflectorNotify
      When submitReflectorConfirm 被呼叫
      Then syncService.killPlayer 應以 "p1" 呼叫

    Scenario: reflectorNotify 確認，清除 pendingInteraction
      Given pendingInteraction.type = reflectorNotify
      When submitReflectorConfirm 被呼叫
      Then syncService.setPendingInteraction(nil) 應被呼叫

    Scenario: reflectorNotify 確認成功，delegate.didClearInteraction(.reflectorNotify) 被呼叫
      When submitReflectorConfirm 成功
      Then delegate.clearedInteractionTypes 應包含 .reflectorNotify

  Rule: handleInteraction / clearInteraction

    Scenario: handleInteraction 設定 currentInteraction 並通知 delegate
      When handleInteraction(counterAttackInteraction) 被呼叫
      Then sut.currentInteraction.type 應為 counterAttack
      And delegate.receivedInteractions 應包含此互動

    Scenario: clearInteraction 通知 delegate 並清空 currentInteraction
      Given currentInteraction 為 gravediggerChoice
      When clearInteraction 被呼叫
      Then delegate.clearedInteractionTypes 應包含 gravediggerChoice
      And sut.currentInteraction 應為 nil

    Scenario: 無 currentInteraction 時 clearInteraction 不呼叫 delegate
      Given currentInteraction 為 nil
      When clearInteraction 被呼叫
      Then delegate.clearedInteractionTypes 應為空

  Rule: State query computed properties

    Scenario: pendingInteraction.type = counterAttack → isCounterAttackInteraction = true
    Scenario: pendingInteraction.type = 其他 → isCounterAttackInteraction = false
    Scenario: pendingInteraction.type = reflectorNotify → isReflectorNotifyInteraction = true
    Scenario: pendingInteraction.type ∈ {soulTraderChoice, soulTraderViewFaction, soulTraderViewTokens} → isSoulTraderInteraction = true
    Scenario: pendingInteraction.type ∈ {gravediggerChoice, gravediggerAction} → isGravediggerInteraction = true
