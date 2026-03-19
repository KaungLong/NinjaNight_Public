# 行動階段
# 純邏輯層測試（已完整覆蓋）：
#   GameEngineTests — processAction 驗證、子階段推進、完整循環
# 注意：Spy/Hermit 的 dead/unknown target 驗證由 ActionExecutor（async Firebase）負責，屬整合測試範疇

Feature: 行動階段出牌驗證與執行
  行動階段依序進行密探、隱士、騙徒、盲眼刺客、上忍五個子階段。
  每個子階段只能出對應類型的牌，依編號由小到大執行效果。

  Rule: 出牌前提條件驗證

    Scenario: 遊戲尚未開始時出牌應失敗
      Given 遊戲引擎尚無任何遊戲狀態
      When 玩家 p1 嘗試在密探子階段出密探牌
      Then 應拒絕出牌
      And 錯誤訊息應包含「尚未開始」

    Scenario: 非行動階段時出牌應失敗
      Given 當前遊戲處於「徵召階段」
      When 玩家 p1 嘗試在密探子階段出密探牌
      Then 應拒絕出牌
      And 錯誤訊息應包含「行動階段」

    Scenario: 子階段不符時出牌應失敗
      Given 當前遊戲處於行動階段的「隱士」子階段
      When 玩家 p1 嘗試在密探子階段出密探牌
      Then 應拒絕出牌

    Scenario: 階段與子階段皆正確時出牌應成功
      Given 當前遊戲處於行動階段的「密探」子階段
      When 玩家 p1 嘗試在密探子階段出密探牌
      Then 應允許出牌

  Rule: 密探效果 — 查看流派牌

    Scenario: 密探查看存活玩家，成功揭露流派牌
      Given 當前遊戲有玩家 actor（仙鶴派 1 號）和玩家 target（蓮花派 2 號）
      And target 存活
      When actor 打出密探牌指定 target
      Then 應成功執行
      And 揭示資訊中應包含 target 的蓮花派流派牌

    Scenario: 密探指定已死亡玩家，應失敗
      Given 當前遊戲有玩家 actor 和已死亡的玩家 target
      When actor 打出密探牌指定 target
      Then 應拒絕執行
      And 錯誤訊息應包含「已死亡」

    Scenario: 密探指定不存在的玩家，應失敗
      Given 當前遊戲只有玩家 actor
      When actor 打出密探牌指定不存在的 nonexistent
      Then 應拒絕執行
      And 錯誤訊息應包含「無效」

  Rule: 隱士效果 — 查看流派牌與一張忍者牌

    Scenario: 隱士查看存活玩家，同時揭露流派牌與忍者牌
      Given 當前遊戲有玩家 actor 和持有密探與騙徒牌的玩家 target
      And target 存活
      When actor 打出隱士牌指定 target
      Then 應成功執行
      And 揭示資訊中應包含 target 的流派牌
      And 揭示資訊中應包含 target 的一張忍者牌

  Rule: 被動牌不可主動打出

    Scenario: 嘗試主動打出首腦牌應失敗
      Given 當前遊戲有玩家 actor
      When actor 嘗試主動打出首腦牌
      Then 應拒絕執行
      And 錯誤訊息應包含「被動」

    Scenario: 嘗試主動打出殉道者牌應失敗
      Given 當前遊戲有玩家 actor
      When actor 嘗試主動打出殉道者牌
      Then 應拒絕執行
      And 錯誤訊息應包含「反制」

  Rule: 子階段推進循環

    Scenario: 從密探子階段推進應進入隱士子階段
      Given 當前遊戲處於行動階段的「密探」子階段
      When 推進至下一個子階段
      Then 當前子階段應為「隱士」

    Scenario: 五個子階段依序完整循環
      Given 當前遊戲處於行動階段的「密探」子階段
      When 連續推進 4 次子階段
      Then 依序應經過「隱士」、「騙徒」、「盲眼刺客」、「上忍」

    Scenario: 更新遊戲階段
      Given 當前遊戲處於「徵召階段」
      When 將遊戲階段更新為「行動階段」
      Then 當前遊戲階段應為「行動階段」

    Scenario: 啟動行動階段時子階段應重置為密探
      Given 當前遊戲處於「徵召階段」
      When 啟動行動階段
      Then 遊戲階段應為「行動階段」
      And 子階段應為「密探」
