# 上忍階段互動
# 對應實作：
#   純邏輯層（可單元測試）：ActionResolver.resolveJonin / finalizeJonin
#   副作用層（整合測試）：ActionExecutor.executeJonin, JoninPhaseHandler.handleKillDecision
#   執行管理層：ActionExecutionManager.collectCardsToExecute / processQueueEntry

Feature: 上忍階段
  上忍牌提供「查看目標流派牌，之後可選擇是否擊殺」的兩步驟互動。
  不同於密探（只查看），上忍讓持有者在知情後才決定是否動手。
  若選擇擊殺，目標可使用反制牌（殉道者 / 還施僧）應對。

  Background:
    Given 當前遊戲處於行動階段的「上忍」子階段

  Rule: 第一步 — 查看目標的流派牌
    # 注意：第一步的純邏輯（查看流派牌）由 ActionExecutor.executeJonin 負責，
    # 不走 ActionResolver.resolve 路徑。此 Rule 的驗證為整合層，無對應單元測試。

    Scenario: 上忍查看存活目標的流派牌
      # 技術層：ActionExecutor.executeJonin（async Firebase）
      Given 玩家 actor 持有上忍牌
      And 玩家 target 是蓮花派 3 號且存活
      When actor 打出上忍牌指定 target
      Then actor 應看到 target 的流派牌（蓮花派 3 號）
      And 此資訊僅 actor 可見

  Rule: 第二步 — 擊殺決定

    Scenario: 上忍選擇擊殺 — 目標無反制牌，直接死亡
      # 技術層：ActionResolver.finalize(joninAction, gameState, reaction: nil)
      Given actor 已查看 target 的流派牌
      And target 手上沒有任何反制牌
      When actor 選擇擊殺 target（reaction 為 nil）
      Then target 應死亡（killResult.success = true）
      And 攻擊未被反制（wasCountered = false）

    Scenario: 上忍選擇擊殺 — 目標持有反制牌，進入反制判定
      # 技術層：ActionSubPhaseHandler.handleCounterAttackReaction → 實際反制牌使用
      Given actor 已查看 target 的流派牌
      And target 手上持有還施僧
      When actor 選擇擊殺 target
      Then 系統應進入等待 target 反制決定的互動狀態

    Scenario: 上忍選擇放過 — 目標不受任何影響
      # 技術層：JoninPhaseHandler.handleKillDecision(shouldKill: false)
      Given actor 已查看 target 的流派牌
      When actor 選擇不擊殺（放過）target
      Then target 應存活且不受任何影響
      And 系統廣播「上忍選擇放過 target」的日誌

  Rule: 上忍擊殺可被反制牌應對（與盲眼刺客相同機制）

    Scenario: 上忍擊殺 + 殉道者反制，目標死亡並獲得榮譽標記
      # 技術層：ActionResolver.finalize(reaction.data["counterType"] = "martyr")
      Given actor 選擇擊殺 target
      And target 手上持有殉道者
      When target 選擇使用殉道者（reaction.accept = true, counterType = "martyr"）
      Then 行動結果應標示「殉道者反制（killResult.counterType = .martyr）」
      And target 應死亡（killResult.success = true）
      And attacker 應存活（killResult.attackerKilled = false）

    Scenario: 上忍擊殺 + 還施僧反制，攻擊者被反殺
      # 技術層：ActionResolver.finalize(reaction.data["counterType"] = "reflector")
      Given actor 選擇擊殺 target
      And target 手上持有還施僧
      When target 選擇使用還施僧（reaction.accept = true, counterType = "reflector"）
      Then 行動結果應標示「還施僧反制（killResult.counterType = .reflector）」
      And target 應存活（killResult.success = false or wasCountered）
      And actor 應死亡（killResult.attackerKilled = true）

  Rule: 上忍編號決定執行順序（小號先執行）

    Scenario: 同一輪有多名上忍，依編號由小到大執行
      # 技術層：ActionExecutionManager.collectCardsToExecute → cards.sort { $0.card.number < $1.card.number }
      # 驗證：純排序邏輯可用 sortedByCardNumber() 靜態方法單元測試
      Given 玩家 A 持有上忍 1 號，玩家 B 持有上忍 4 號
      When 上忍階段開始結算
      Then 上忍 1 號（玩家 A）應先執行
      And 上忍 4 號（玩家 B）後執行

  Rule: 已死亡的上忍持有者跳過執行

    Scenario: 上忍持有者在執行前已死亡，其牌不執行
      # 技術層：ActionExecutionManager.processQueueEntry → isAlive 檢查
      # 驗證：死亡跳過判定可用 ExecutionQueuePolicy.shouldSkip(player:) 靜態方法單元測試
      Given 玩家 actor 持有上忍牌並在選牌階段提交
      And actor 在上忍階段開始前被其他效果擊殺
      When 輪到 actor 的上忍牌執行
      Then actor 的上忍牌應跳過不執行
