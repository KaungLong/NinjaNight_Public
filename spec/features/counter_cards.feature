# 反制牌機制
# 純邏輯層測試：
#   ReactionResolverTests — finalize(.blindAssassin) 三種反制情境
#   TricksterEffectTests  — judge 無視反制 (buildTricksterResult)
#   ServiceIntegrationTests — NinjaCardType.isCounterCard 判斷
# 注意：「進入等待反應狀態」由 ActionExecutor.executeAssassin（async）負責，屬整合測試範疇

Feature: 反制牌機制
  當玩家被盲眼刺客或上忍攻擊時，可選擇使用反制牌（殉道者 / 還施僧）。
  裁判（騙徒 6 號）的擊殺不受任何反制牌影響。

  Background:
    Given 當前遊戲處於行動階段

  Rule: 盲眼刺客 — 基本攻擊流程

    Scenario: 目標沒有反制牌，攻擊成功，目標死亡
      Given 玩家 attacker 準備打出盲眼刺客
      And 玩家 target 手上沒有任何反制牌
      When attacker 打出盲眼刺客指定 target
      And target 選擇不使用反制牌
      Then 攻擊應成功
      And target 應死亡
      And 攻擊未被反制

    Scenario: 目標持有還施僧，攻擊前應先等待目標反應
      Given 玩家 attacker 準備打出盲眼刺客
      And 玩家 target 手上持有還施僧
      When attacker 打出盲眼刺客指定 target
      Then 系統應進入等待 target 反制決定的狀態

  Rule: 殉道者 — 死亡並獲得榮譽標記

    Scenario: 目標使用殉道者，仍然死亡但觸發標記獎勵
      Given 玩家 attacker 準備打出盲眼刺客
      And 玩家 target 手上持有殉道者
      When attacker 打出盲眼刺客指定 target
      And target 選擇使用殉道者
      Then 攻擊應成功
      And target 應死亡
      And 本次攻擊應標記為「殉道者反制」
      And 攻擊者應存活

  Rule: 還施僧 — 存活並反殺攻擊者

    Scenario: 目標使用還施僧，攻擊者被反殺，目標存活
      Given 玩家 attacker 準備打出盲眼刺客
      And 玩家 target 手上持有還施僧
      When attacker 打出盲眼刺客指定 target
      And target 選擇使用還施僧
      Then target 應存活
      And attacker 應死亡
      And 本次攻擊應標記為「還施僧反制」

  Rule: 裁判（騙徒 6 號）— 無法被反制

    Scenario: 裁判擊殺無視還施僧，目標直接死亡
      Given 玩家 judge 準備打出 6 號騙徒（裁判）
      And 玩家 target 手上持有還施僧
      When judge 打出裁判牌指定 target
      Then 攻擊應成功
      And target 應死亡
      And 本次攻擊未被反制
