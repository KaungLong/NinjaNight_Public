//
//  HandlerLookupTests.swift
//  NinjaNightTests
//
//  Created by NinjaNight on 2026/2/12.
//  驗證 NinjaCardType 與 ActionSubPhase 的雙向映射一致性
//

import XCTest
@testable import NinjaNight

final class HandlerLookupTests: XCTestCase {

    // MARK: - Test 1: 每個主動牌的 actionSubPhase 不為 nil

    func testActiveCards_haveNonNilActionSubPhase() {
        for cardType in NinjaCardType.activeCards {
            XCTAssertNotNil(
                cardType.actionSubPhase,
                "\(cardType.rawValue) is an active card but actionSubPhase is nil"
            )
        }
    }

    // MARK: - Test 2: 被動/反制牌的 actionSubPhase 為 nil

    func testSpecialCards_haveNilActionSubPhase() {
        for cardType in NinjaCardType.specialCards {
            XCTAssertNil(
                cardType.actionSubPhase,
                "\(cardType.rawValue) is a special card but actionSubPhase is not nil"
            )
        }
    }

    // MARK: - Test 3: isActiveCard == true 與 actionSubPhase != nil 一致

    func testIsActiveCard_consistentWithActionSubPhase() {
        for cardType in NinjaCardType.allCases {
            if cardType.isActiveCard {
                XCTAssertNotNil(
                    cardType.actionSubPhase,
                    "\(cardType.rawValue): isActiveCard is true but actionSubPhase is nil"
                )
            } else {
                XCTAssertNil(
                    cardType.actionSubPhase,
                    "\(cardType.rawValue): isActiveCard is false but actionSubPhase is not nil"
                )
            }
        }
    }

    // MARK: - Test 4: ActionSubPhase.cardType 與 NinjaCardType.actionSubPhase 雙向映射一致

    func testBidirectionalMapping_actionSubPhaseAndCardType() {
        // 方向 A: ActionSubPhase → cardType → actionSubPhase 應回到原值
        for subPhase in ActionSubPhase.allCases {
            let cardType = subPhase.cardType
            XCTAssertEqual(
                cardType.actionSubPhase, subPhase,
                "Roundtrip failed: ActionSubPhase.\(subPhase) → \(cardType.rawValue) → \(String(describing: cardType.actionSubPhase))"
            )
        }

        // 方向 B: NinjaCardType (active) → actionSubPhase → cardType 應回到原值
        for cardType in NinjaCardType.activeCards {
            guard let subPhase = cardType.actionSubPhase else {
                XCTFail("\(cardType.rawValue) has nil actionSubPhase")
                continue
            }
            XCTAssertEqual(
                subPhase.cardType, cardType,
                "Roundtrip failed: \(cardType.rawValue) → \(subPhase) → \(subPhase.cardType.rawValue)"
            )
        }
    }

    // MARK: - Test 5: ActionSubPhase 覆蓋所有主動牌類型

    func testAllActiveCardTypes_coveredByActionSubPhase() {
        let subPhaseCardTypes = Set(ActionSubPhase.allCases.map { $0.cardType })
        let activeCardTypes = Set(NinjaCardType.activeCards)
        XCTAssertEqual(
            subPhaseCardTypes, activeCardTypes,
            "ActionSubPhase cases do not cover all active card types. Missing: \(activeCardTypes.subtracting(subPhaseCardTypes))"
        )
    }
}
