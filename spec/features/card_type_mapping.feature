# 忍者牌類型與行動子階段映射
# 對應測試：HandlerLookupTests

Feature: 忍者牌類型與行動子階段雙向映射
  每種主動牌（密探、隱士、騙徒、盲眼刺客、上忍）對應一個行動子階段。
  被動牌和反制牌不對應任何子階段，不可主動打出。
  這個映射必須保持雙向一致，確保系統能正確路由每張牌到對應的 Handler。

  Rule: 主動牌必須有對應子階段

    Scenario: 所有主動牌類型都有非空的 actionSubPhase
      Given 系統定義的所有主動牌類型（密探、隱士、騙徒、盲眼刺客、上忍）
      When 查詢每種主動牌的 actionSubPhase
      Then 每種主動牌的 actionSubPhase 都不應為 nil

  Rule: 被動牌與反制牌沒有對應子階段

    Scenario: 所有特殊牌（被動/反制）的 actionSubPhase 為 nil
      Given 系統定義的特殊牌類型（首腦、殉道者、還施僧）
      When 查詢每種特殊牌的 actionSubPhase
      Then 每種特殊牌的 actionSubPhase 都應為 nil

  Rule: isActiveCard 屬性與 actionSubPhase 一致

    Scenario: isActiveCard 為 true 的牌必有 actionSubPhase
      Given 遍歷所有忍者牌類型
      When 某種牌的 isActiveCard 為 true
      Then 該牌的 actionSubPhase 不應為 nil

    Scenario: isActiveCard 為 false 的牌不應有 actionSubPhase
      Given 遍歷所有忍者牌類型
      When 某種牌的 isActiveCard 為 false
      Then 該牌的 actionSubPhase 應為 nil

  Rule: ActionSubPhase ↔ NinjaCardType 雙向映射一致

    Scenario: 從 ActionSubPhase 出發的往返映射
      Given 所有 ActionSubPhase 案例（密探、隱士、騙徒、盲眼刺客、上忍）
      When 對每個子階段執行：子階段 → cardType → actionSubPhase
      Then 最終得到的子階段應與原始子階段相同

    Scenario: 從 NinjaCardType（主動牌）出發的往返映射
      Given 所有主動牌類型
      When 對每種主動牌執行：cardType → actionSubPhase → cardType
      Then 最終得到的牌類型應與原始牌類型相同

    Scenario: ActionSubPhase 覆蓋所有主動牌類型
      Given 系統定義的所有 ActionSubPhase 案例
      And 系統定義的所有主動牌類型
      When 比較兩者的牌類型集合
      Then ActionSubPhase 對應的牌類型集合應完全等於主動牌類型集合
