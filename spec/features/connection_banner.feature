# 連線狀態橫幅顯示邏輯
# 純邏輯層測試（已完整覆蓋）：
#   ConnectionBannerPresenterTests — shouldShow / text / icon / color 全部 4 種狀態

Feature: 連線狀態橫幅顯示邏輯
  根據目前的連線狀態（connected / reconnecting / disconnected / unknown），
  決定是否顯示橫幅、顯示文字、圖示與顏色。

  Rule: 橫幅可見性 — shouldShow

    Scenario: 斷線時應顯示橫幅
      Given 目前連線狀態為「disconnected」
      Then shouldShow 應回傳 true

    Scenario: 重連中應顯示橫幅
      Given 目前連線狀態為「reconnecting」
      Then shouldShow 應回傳 true

    Scenario: 已連線時不顯示橫幅
      Given 目前連線狀態為「connected」
      Then shouldShow 應回傳 false

    Scenario: 狀態未知時不顯示橫幅
      Given 目前連線狀態為「unknown」
      Then shouldShow 應回傳 false

  Rule: 橫幅文字 — text

    Scenario: 斷線且無排隊請求，顯示網路中斷訊息
      Given 目前連線狀態為「disconnected」
      And 排隊中的請求數為 0
      Then 文字應包含「網路中斷」
      And 文字不應包含「排隊」

    Scenario: 斷線且有排隊請求，顯示排隊數量
      Given 目前連線狀態為「disconnected」
      And 排隊中的請求數為 3
      Then 文字應包含「3」
      And 文字應包含「排隊」

    Scenario: 重連中且無排隊請求，顯示同步訊息
      Given 目前連線狀態為「reconnecting」
      And 排隊中的請求數為 0
      Then 文字應包含「同步」
      And 文字不應包含「排隊」

    Scenario: 重連中且有排隊請求，顯示排隊數量
      Given 目前連線狀態為「reconnecting」
      And 排隊中的請求數為 5
      Then 文字應包含「5」
      And 文字應包含「排隊」

    Scenario: 已連線時文字不為空
      Given 目前連線狀態為「connected」
      Then 文字不應為空字串

    Scenario: 狀態未知時文字為空
      Given 目前連線狀態為「unknown」
      Then 文字應為空字串

  Rule: 橫幅圖示 — icon

    Scenario: 斷線顯示 wifi.slash 圖示
      Given 目前連線狀態為「disconnected」
      Then 圖示應為「wifi.slash」

    Scenario: 重連中顯示旋轉箭頭圖示
      Given 目前連線狀態為「reconnecting」
      Then 圖示應為「arrow.triangle.2.circlepath」

    Scenario: 已連線顯示 wifi 圖示
      Given 目前連線狀態為「connected」
      Then 圖示應為「wifi」

    Scenario: 狀態未知顯示問號圖示
      Given 目前連線狀態為「unknown」
      Then 圖示應為「questionmark.circle」

  Rule: 橫幅顏色 — color

    Scenario: 四種狀態各自對應不同顏色
      When 取得四種連線狀態（disconnected / reconnecting / connected / unknown）各自的顏色
      Then 四個顏色應互不相同
