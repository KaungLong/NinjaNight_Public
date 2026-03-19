# 勝負判定
# 對應測試：WinConditionCheckerTests (#5, #6, #7, #8), GameEngineTests (#17)

Feature: 單局勝負判定
  每局行動階段結束後，比較兩派存活玩家的流派編號序列，判定勝負。
  特殊牌（首腦）和特殊陣營（浪人）有獨立的勝利條件，優先於一般判定。

  Rule: 一般勝負 — 流派編號序列比較

    Scenario: 蓮花派最小編號較小，蓮花派勝
      Given 蓮花派存活玩家的流派編號為 [1, 3]
      And 仙鶴派存活玩家的流派編號為 [2, 4]
      When 判定本局勝者
      Then 本局勝者應為蓮花派

    Scenario: 仙鶴派最小編號較小，仙鶴派勝
      Given 蓮花派存活玩家的流派編號為 [2, 4]
      And 仙鶴派存活玩家的流派編號為 [1, 3]
      When 判定本局勝者
      Then 本局勝者應為仙鶴派

    Scenario: 最小編號相同時比較次小編號
      Given 蓮花派存活玩家的流派編號為 [1, 4]
      And 仙鶴派存活玩家的流派編號為 [1, 2]
      When 判定本局勝者
      Then 本局勝者應為仙鶴派

  Rule: 全滅勝利

    Scenario: 蓮花派全滅，仙鶴派勝
      Given 蓮花派所有玩家皆已死亡
      And 仙鶴派有存活玩家
      When 判定本局勝者
      Then 本局勝者應為仙鶴派

    Scenario: 仙鶴派全滅，蓮花派勝
      Given 蓮花派有存活玩家
      And 仙鶴派所有玩家皆已死亡
      When 判定本局勝者
      Then 本局勝者應為蓮花派

  Rule: 平手時蓮花派獲勝（預設規則）

    Scenario: 雙方皆全滅，蓮花派獲勝
      Given 蓮花派所有玩家皆已死亡
      And 仙鶴派所有玩家皆已死亡
      When 判定本局勝者
      Then 本局勝者應為蓮花派

    Scenario: 雙方存活編號完全相同，蓮花派獲勝
      Given 蓮花派存活玩家的流派編號為 [1, 2, 3]
      And 仙鶴派存活玩家的流派編號為 [1, 2, 3]
      When 判定本局勝者
      Then 本局勝者應為蓮花派

  Rule: 首腦牌 — 存活即直接獲勝

    Scenario: 持有首腦牌的仙鶴派玩家存活，仙鶴派直接獲勝
      Given 一位仙鶴派玩家存活且持有首腦牌
      And 蓮花派有存活玩家
      When 判定本局勝者
      Then 本局勝者應為仙鶴派

    Scenario: 持有首腦牌的玩家死亡，不觸發首腦效果
      Given 一位仙鶴派玩家已死亡且持有首腦牌
      And 蓮花派存活玩家的流派編號為 [1]
      And 仙鶴派存活玩家的流派編號為 [2]
      When 判定本局勝者
      Then 本局勝者應為蓮花派（依一般規則）

    Scenario: 浪人持有首腦牌並存活，浪人獨自獲勝
      Given 一位浪人玩家存活且持有首腦牌
      And 蓮花派有存活玩家
      When 判定本局勝者
      Then 本局勝者應為浪人

  Rule: 浪人陣營 — 存活即得分

    Scenario: 浪人存活，checkRoninVictory 回傳 true
      Given 一位浪人玩家存活
      And 蓮花派有存活玩家
      When 檢查浪人勝利條件
      Then 應回傳浪人勝利

    Scenario: 浪人死亡，checkRoninVictory 回傳 false
      Given 一位浪人玩家已死亡
      And 蓮花派有存活玩家
      When 檢查浪人勝利條件
      Then 應回傳浪人未獲勝
