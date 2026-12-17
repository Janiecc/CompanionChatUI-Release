import XCTest

final class ChatDemoUITests: XCTestCase {
    @MainActor
    func testMomentsCommentKeepsCardBottomAboveKeyboard() {
        let app = XCUIApplication()
        app.launch()

        let conversation = app.buttons["chat.conversation.weekend"]
        XCTAssertTrue(conversation.waitForExistence(timeout: 5))
        conversation.tap()
        app.buttons["chat.window.info"].tap()
        let moments = app.buttons["chat.info.tab.moments"]
        XCTAssertTrue(moments.waitForExistence(timeout: 5))
        moments.tap()

        app.buttons["chat.info.moments.actions"].firstMatch.tap()
        let comment = app.buttons["chat.info.moments.comment"].firstMatch
        XCTAssertTrue(comment.waitForExistence(timeout: 3))
        comment.tap()

        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        let composer = app.textFields["chat.info.moments.composer"]
        let lastComment = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "这个颜色真暖。")).firstMatch
        let aligned = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard composer.isHittable, lastComment.isHittable else { return false }
            let gap = composer.frame.minY - lastComment.frame.maxY
            return composer.frame.maxY <= keyboard.frame.minY + 1 && (0...40).contains(gap)
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [aligned], timeout: 4), .completed)
    }

    @MainActor
    func testLocalChatFlow() {
        let app = XCUIApplication()
        app.launch()

        let seededConversation = app.buttons["chat.conversation.weekend"]
        XCTAssertTrue(seededConversation.waitForExistence(timeout: 5))
        seededConversation.tap()

        let composer = app.textViews["chat.window.draft"]
        XCTAssertTrue(composer.waitForExistence(timeout: 5))
        composer.tap()
        composer.typeText("Hello")
        app.buttons["chat.window.sendOrSticker"].tap()
        let reply = app.staticTexts["收到，我们继续聊吧。"]
        XCTAssertFalse(reply.waitForExistence(timeout: 1))
        XCTAssertTrue(reply.waitForExistence(timeout: 8))

        let infoButton = app.buttons["chat.window.info"]
        infoButton.tap()
        let infoBack = app.buttons["chat.info.back"]
        XCTAssertTrue(infoBack.waitForExistence(timeout: 5))
        let cache = app.descendants(matching: .any).matching(identifier: "chat.info.cache").firstMatch
        XCTAssertTrue(cache.waitForExistence(timeout: 3))
        let cacheUpdated = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "71.8"), object: cache)
        XCTAssertEqual(XCTWaiter.wait(for: [cacheUpdated], timeout: 4), .completed)

        app.buttons["chat.info.tab.wallpaper"].tap()
        XCTAssertTrue(app.buttons["添加背景"].waitForExistence(timeout: 3))
        let momentsTab = app.buttons["chat.info.tab.moments"]
        let informationTab = app.buttons["chat.info.tab.information"]
        momentsTab.tap()
        XCTAssertTrue(momentsTab.isSelected)
        let like = app.buttons.matching(identifier: "chat.info.moments.like").firstMatch
        XCTAssertTrue(like.waitForExistence(timeout: 3))
        let previouslyLiked = like.isSelected
        like.tap()
        XCTAssertNotEqual(like.isSelected, previouslyLiked)

        informationTab.tap()
        XCTAssertTrue(informationTab.isSelected)
        momentsTab.tap()
        XCTAssertTrue(like.waitForExistence(timeout: 3))
        XCTAssertNotEqual(like.isSelected, previouslyLiked)
        infoBack.tap()
        XCTAssertTrue(infoButton.waitForExistence(timeout: 3))

        app.buttons["chat.window.back"].tap()
        app.buttons["chat.more"].tap()
        app.buttons["Chat设置"].tap()
        XCTAssertTrue(app.staticTexts["Chat设置"].waitForExistence(timeout: 5))
    }
}
