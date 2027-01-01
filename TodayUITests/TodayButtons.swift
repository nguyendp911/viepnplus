import XCTest

final class TodayButtons:XCTestCase {
    @MainActor private func open(_ id:String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"] = "0"
        app.launch()
        let button = app.descendants(matching:.any).matching(identifier:id).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout:40),id)
        XCTAssertTrue(button.isHittable,id)
        button.tap()
        return app
    }
    @MainActor private func expectLabel(_ element:XCUIElement,_ label:String) {
        let check=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label == %@",label),object:element)
        XCTAssertEqual(XCTWaiter.wait(for:[check],timeout:30),.completed,"Expected "+label+" but saw "+element.label)
    }
    /// Scrolls until the thing can be tapped.
    @MainActor private func reach(_ app:XCUIApplication,_ thing:XCUIElement,_ line:UInt=#line) {
        for _ in 0..<12 where !(thing.exists && thing.isHittable) {app.swipeUp()}
        XCTAssertTrue(thing.exists && thing.isHittable,"not reachable: \(thing)",line:line)
    }
    @MainActor private func start(_ page:Int)->XCUIApplication {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]=String(page)
        app.launch()
        return app
    }
    @MainActor func testFeast() {
        var app=start(221)
        let feast=app.buttons["feast.3"].firstMatch
        XCTAssertTrue(feast.waitForExistence(timeout:45))
        feast.tap()
        XCTAssertTrue(feast.isSelected)
        let chicken=app.buttons["dish.ga"].firstMatch
        reach(app,chicken)
        XCTAssertTrue(chicken.isSelected)
        chicken.tap()
        XCTAssertFalse(app.buttons["dish.ga"].firstMatch.exists && app.buttons["dish.ga"].firstMatch.isSelected)
        app.terminate()
        app=start(223)
        let bag=app.buttons["luck.bag.0"].firstMatch
        XCTAssertTrue(bag.waitForExistence(timeout:45))
        reach(app,bag)
        bag.tap()
        XCTAssertTrue(app.descendants(matching:.any).matching(identifier:"luck.card").firstMatch.waitForExistence(timeout:20))
        app.terminate()
        app=start(220)
        let invite=app.buttons["Mời xông đất"].firstMatch
        XCTAssertTrue(app.buttons["guest.family"].firstMatch.waitForExistence(timeout:45))
        reach(app,invite)
        invite.tap()
        XCTAssertTrue(app.descendants(matching:.any).matching(identifier:"guest.words").firstMatch.waitForExistence(timeout:20))
    }
    @MainActor func testClan() {
        var app=start(239)
        let new=app.buttons["fund.new"].firstMatch
        XCTAssertTrue(new.waitForExistence(timeout:45))
        new.tap()
        let name=app.descendants(matching:.any).matching(identifier:"fund.name").firstMatch
        XCTAssertTrue(name.waitForExistence(timeout:20))
        name.tap()
        name.typeText(" thu")
        let save=app.buttons["fund.save"].firstMatch
        reach(app,save)
        save.tap()
        let card=app.buttons.matching(NSPredicate(format:"label CONTAINS 'Giỗ họ'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout:20))
        reach(app,card)
        card.tap()
        let people=app.buttons["fund.people"].firstMatch
        XCTAssertTrue(people.waitForExistence(timeout:20))
        reach(app,people)
        people.tap()
        let typed=app.descendants(matching:.any).matching(identifier:"fund.typed").firstMatch
        XCTAssertTrue(typed.waitForExistence(timeout:20))
        typed.tap()
        typed.typeText("Bac Tu")
        app.buttons["fund.typed.add"].firstMatch.tap()
        let add=app.buttons["fund.people.save"].firstMatch
        reach(app,add)
        add.tap()
        XCTAssertTrue(app.buttons["fund.member"].firstMatch.waitForExistence(timeout:20))
        // Written to the phone, not only to the page.
        app.terminate()
        app=start(239)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format:"label CONTAINS 'Giỗ họ'")).firstMatch.waitForExistence(timeout:45))
        app.terminate()
        app=start(238)
        let grave=app.buttons["grave.new"].firstMatch
        XCTAssertTrue(grave.waitForExistence(timeout:45))
        grave.tap()
        let who=app.descendants(matching:.any).matching(identifier:"grave.name").firstMatch
        XCTAssertTrue(who.waitForExistence(timeout:20))
        who.tap()
        // Return puts the keyboard away, which would otherwise cover the next button.
        who.typeText("Ong Loc\n")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout:10))
        let pin=app.buttons["grave.pin"].firstMatch
        reach(app,pin)
        pin.tap()
        let spot=app.buttons["grave.spot"].firstMatch
        XCTAssertTrue(spot.waitForExistence(timeout:30),"on screen: "+app.buttons.allElementsBoundByIndex.map(\.label).joined(separator:" | "))
        spot.tap()
        let keep=app.buttons["grave.save"].firstMatch
        XCTAssertTrue(pin.waitForExistence(timeout:20))
        reach(app,keep)
        keep.tap()
        XCTAssertTrue(app.buttons["Chỉ đường"].firstMatch.waitForExistence(timeout:20))
    }
    @MainActor func testGrow() {
        var app=start(244)
        let new=app.buttons["child.new"].firstMatch
        XCTAssertTrue(new.waitForExistence(timeout:45))
        reach(app,new)
        new.tap()
        let name=app.descendants(matching:.any).matching(identifier:"child.name").firstMatch
        XCTAssertTrue(name.waitForExistence(timeout:20))
        name.tap()
        name.typeText("Vy")
        let save=app.buttons["child.save"].firstMatch
        reach(app,save)
        save.tap()
        let child=app.buttons["child.open"].firstMatch
        XCTAssertTrue(child.waitForExistence(timeout:20))
        child.tap()
        let measure=app.buttons["child.measure"].firstMatch
        XCTAssertTrue(measure.waitForExistence(timeout:20))
        reach(app,measure)
        measure.tap()
        let tall=app.textFields["measure.height"].firstMatch
        XCTAssertTrue(tall.waitForExistence(timeout:20))
        tall.tap()
        tall.typeText("50")
        let keep=app.buttons["measure.save"].firstMatch
        reach(app,keep)
        keep.tap()
        XCTAssertTrue(app.staticTexts["50 cm"].firstMatch.waitForExistence(timeout:20))
        app.terminate()
        app=start(240)
        let paper=app.buttons["paper.new"].firstMatch
        XCTAssertTrue(paper.waitForExistence(timeout:45))
        paper.tap()
        let owner=app.descendants(matching:.any).matching(identifier:"paper.owner").firstMatch
        XCTAssertTrue(owner.waitForExistence(timeout:20))
        reach(app,owner)
        owner.tap()
        owner.typeText("An")
        let done=app.buttons["paper.save"].firstMatch
        reach(app,done)
        done.tap()
        XCTAssertTrue(app.buttons["paper.row"].firstMatch.waitForExistence(timeout:20))
    }
    @MainActor func testYear() {
        let app=start(235)
        let film=app.buttons["year.film"].firstMatch
        XCTAssertTrue(film.waitForExistence(timeout:60))
        reach(app,film)
        film.tap()
        XCTAssertTrue(app.buttons["Lưu vào Ảnh"].firstMatch.waitForExistence(timeout:240))
    }
    @MainActor func testPremium() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="40"
        app.launch()
        let button=app.descendants(matching:.any).matching(identifier:"life.2").firstMatch
        // The grid is lazy: a key further down does not exist until it is near.
        XCTAssertTrue(app.descendants(matching:.any).matching(identifier:"premium.library").firstMatch.waitForExistence(timeout:45))
        for _ in 0..<14 where !(button.exists && button.isHittable) {app.swipeUp()}
        XCTAssertTrue(button.exists)
        button.tap()
        let field=app.textFields["Tên việc"]
        XCTAssertTrue(field.waitForExistence(timeout:25))
        field.tap()
        field.typeText("ViePN")
        app.buttons["Thêm vào hàng chờ"].firstMatch.tap()
        if !app.buttons["Lưu 1 việc vào Kế hoạch"].waitForExistence(timeout:3) {app.swipeUp()}
        XCTAssertTrue(app.buttons["Lưu 1 việc vào Kế hoạch"].waitForExistence(timeout:20))
    }
    @MainActor func testCapsule() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="131"
        // The test runner waits for a page to rest, which a ticking countdown never does.
        app.launchArguments+=["-motion","NO"]
        app.launch()
        let write=app.buttons["capsule.write"].firstMatch
        XCTAssertTrue(write.waitForExistence(timeout:45))
        if !write.isHittable {app.swipeUp()}
        write.tap()
        let who=app.textFields["capsule.who"].firstMatch
        XCTAssertTrue(who.waitForExistence(timeout:25))
        who.tap()
        // Return moves on to the wish, so no tap has to find a field behind the keyboard.
        who.typeText("Me\n")
        app.typeText("Binh an")
        app.buttons["Xong"].firstMatch.tap()
        let save=app.buttons["capsule.save"].firstMatch
        for _ in 0..<3 where !save.isHittable {app.swipeUp()}
        save.tap()
        XCTAssertTrue(app.buttons["capsule.send"].waitForExistence(timeout:25))
        app.buttons["capsule.send"].tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout:40))
    }
    @MainActor func testGroup() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="150"
        app.launch()
        let make=app.buttons["group.make"].firstMatch
        XCTAssertTrue(app.buttons["group.scan"].firstMatch.waitForExistence(timeout:45))
        for _ in 0..<3 where !make.isHittable {app.swipeUp()}
        make.tap()
        let name=app.textFields["group.name"].firstMatch,go=app.buttons["group.go"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout:25))
        name.tap()
        name.typeText("Me Ha\n")
        for _ in 0..<4 where !go.isHittable {app.swipeUp()}
        XCTAssertTrue(go.isHittable && go.isEnabled)
        app.buttons["Hủy"].firstMatch.tap()
        let paste=app.buttons["group.paste"].firstMatch
        for _ in 0..<3 where !paste.isHittable {app.swipeDown()}
        paste.tap()
        let field=app.alerts.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout:20))
        field.typeText("https://vie.info.vn/family/")
        app.alerts.buttons["Tiếp tục"].tap()
        XCTAssertTrue(app.staticTexts["Đây không phải liên kết mời vào nhóm. Hãy chép lại cả tin nhắn có liên kết."].waitForExistence(timeout:20))
    }
    @MainActor func testAtelier() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="30"
        app.launch()
        let button=app.descendants(matching:.any).matching(identifier:"atelier.create").firstMatch
        XCTAssertTrue(button.waitForExistence(timeout:45))
        button.tap()
        let save=app.buttons["atelier.save"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout:35))
        if !save.isHittable {app.swipeUp()}
        save.tap()
        XCTAssertTrue(app.buttons["atelier.save"].firstMatch.waitForExistence(timeout:15))
        expectLabel(app.buttons["atelier.save"].firstMatch,"Đã lưu")
    }
    @MainActor func testStories() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="140"
        app.launch()
        let question=app.staticTexts["story.question"].firstMatch
        XCTAssertTrue(question.waitForExistence(timeout:60))
        let first=question.label
        let other=app.buttons["story.other"].firstMatch
        if !other.isHittable {app.swipeUp()}
        other.tap()
        let changed=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label != %@",first),object:question)
        XCTAssertEqual(XCTWaiter.wait(for:[changed],timeout:20),.completed)
        app.buttons["story.write"].firstMatch.tap()
        let field=app.alerts.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout:20))
        field.typeText("Con trau ten gi?")
        app.alerts.buttons["Thêm"].tap()
        expectLabel(question,"Con trau ten gi?")
    }
    @MainActor func testDailyKorean() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="0"
        app.launch()
        let save=app.buttons["korean.bookmark"]
        XCTAssertTrue(save.waitForExistence(timeout:45))
        // The phrase of the day closes the page.
        for _ in 0..<8 where !save.isHittable {app.swipeUp()}
        XCTAssertTrue(save.isHittable)
        let speed=app.buttons["korean.speed"]
        XCTAssertTrue(app.buttons["korean.play"].exists)
        speed.tap()
        expectLabel(speed,"Nghe chậm")
        speed.tap()
        expectLabel(speed,"Tốc độ thường")
        save.tap()
        expectLabel(save,"Bỏ lưu câu")
        app.buttons["korean.library"].tap()
        XCTAssertTrue(titled(app,"Tiếng Hàn mỗi ngày",20))
        app.buttons["Đã lưu"].firstMatch.tap()
        XCTAssertTrue(app.buttons["korean.play"].firstMatch.waitForExistence(timeout:15))
        app.buttons["Đóng"].firstMatch.tap()
        XCTAssertTrue(save.waitForExistence(timeout:15))
        save.tap()
        expectLabel(save,"Lưu câu")
    }
    @MainActor func testAlbum() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="17"
        app.launchEnvironment["TEST_PAUSED_REEL"]="1"
        app.launch()
        let play=app.buttons["album.play"]
        XCTAssertTrue(play.waitForExistence(timeout:60))
        XCTAssertTrue(app.buttons["album.past"].exists)
        app.buttons["tree.leafGuide"].tap()
        XCTAssertTrue(app.staticTexts["Lá nâu đỏ"].waitForExistence(timeout:20))
        app.buttons["Đóng"].firstMatch.tap()
        app.buttons["tree.canopy"].tap()
        for i in 0..<3 {
            let task=app.buttons["tree.task.\(i)"]
            XCTAssertTrue(task.waitForExistence(timeout:20))
            task.tap()
            XCTAssertFalse(task.isEnabled)
        }
        XCTAssertTrue(app.staticTexts["Đã nhận hoa thưởng"].waitForExistence(timeout:12))
        if !play.isHittable {app.swipeUp()}
        play.tap()
        let pause=app.buttons["reel.play"]
        XCTAssertTrue(pause.waitForExistence(timeout:25))
        XCTAssertTrue(app.staticTexts["Mùa vàng trên núi"].waitForExistence(timeout:20))
        expectLabel(pause,"Tiếp tục")
        app.buttons["reel.next"].tap()
        XCTAssertTrue(app.staticTexts["Bến đêm"].waitForExistence(timeout:15))
        pause.tap()
        expectLabel(pause,"Tạm dừng")
        pause.tap()
        expectLabel(pause,"Tiếp tục")
        app.buttons["reel.close"].tap()
        let card=app.buttons.matching(identifier:"album.group").firstMatch
        for _ in 0..<3 {
            if card.exists && card.isHittable {break}
            app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.76)).press(forDuration:0.1,thenDragTo:app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.48)),withVelocity:.slow,thenHoldForDuration:0.3)
        }
        XCTAssertTrue(card.waitForExistence(timeout:30))
        XCTAssertTrue(card.isHittable)
        card.tap()
        let photos=app.buttons.matching(identifier:"album.dayPhoto")
        XCTAssertTrue(photos.firstMatch.waitForExistence(timeout:20))
        XCTAssertEqual(photos.count,2)
        XCTAssertTrue(app.buttons["album.dayPlay"].exists)
        if !photos.firstMatch.isHittable {app.swipeUp()}
        photos.firstMatch.tap()
        XCTAssertTrue(titled(app,"Kỷ niệm",25))
        app.buttons["Xem toàn màn hình"].firstMatch.tap()
        XCTAssertTrue(app.buttons["album.closeLarge"].firstMatch.waitForExistence(timeout:20))
    }
    @MainActor func testPet() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="19"
        app.launch()
        let rabbit=app.buttons["pet.kind.2"]
        XCTAssertTrue(rabbit.waitForExistence(timeout:45))
        XCTAssertTrue(rabbit.isHittable)
        rabbit.tap()
        expectLabel(app.staticTexts["pet.nickname"],"Bông")
        let stroke=app.descendants(matching:.any).matching(identifier:"pet.stroke").firstMatch
        XCTAssertTrue(stroke.waitForExistence(timeout:15))
        let show=app.buttons["pet.perform"]
        XCTAssertTrue(show.waitForExistence(timeout:15))
        show.tap()
        app.buttons["pet.jump"].tap()
        stroke.tap()
        XCTAssertTrue(app.staticTexts["73"].waitForExistence(timeout:15))
        for i in 0..<3 {
            let button=app.buttons["pet.action.\(i)"]
            XCTAssertTrue(button.waitForExistence(timeout:20))
            button.tap()
            XCTAssertFalse(button.isEnabled)
            if i==1 {
                let ball=app.buttons["pet.ball"]
                ball.tap()
                XCTAssertTrue(ball.label.contains("Ném tiếp"))
            }
        }
        XCTAssertTrue(app.staticTexts["Đang ngủ ngon"].waitForExistence(timeout:15))
    }
    @MainActor func testWelcome() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="0"
        app.launchEnvironment["WELCOME"]="1"
        app.launch()
        let next=app.buttons["welcome.next"]
        XCTAssertTrue(next.waitForExistence(timeout:60))
        next.tap()
        XCTAssertTrue(app.staticTexts["Cả nhà trong một cuốn lịch"].waitForExistence(timeout:20))
        next.tap()
        let rabbit=app.buttons["welcome.pet.2"]
        XCTAssertTrue(rabbit.waitForExistence(timeout:20))
        rabbit.tap()
        expectLabel(next,"Chọn Bông")
        next.tap()
        let jade=app.buttons["welcome.ink.1"]
        XCTAssertTrue(jade.waitForExistence(timeout:20))
        jade.tap()
        XCTAssertTrue(jade.isSelected)
        next.tap()
        XCTAssertTrue(next.waitForNonExistence(timeout:20))
        XCTAssertTrue(app.descendants(matching:.any).matching(identifier:"home.pet").firstMatch.isHittable)
    }
    @MainActor func testOutdoors() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="19"
        app.launch()
        let door=app.buttons["pet.outdoors"]
        XCTAssertTrue(door.waitForExistence(timeout:45))
        if !door.isHittable {app.swipeUp()}
        door.tap()
        let place=app.buttons["life.place"]
        XCTAssertTrue(place.waitForExistence(timeout:30))
        place.tap()
        let shutter=app.buttons["life.shutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout:20))
        app.buttons["life.pet.1"].tap()
        XCTAssertTrue(app.buttons["life.pet.1"].isSelected)
        app.buttons["life.trick.5"].tap()
        shutter.tap()
        let album=app.buttons["shot.album"]
        XCTAssertTrue(album.waitForExistence(timeout:30))
        album.tap()
        expectLabel(album,"Đã vào Album")
        app.buttons["shot.close"].tap()
        XCTAssertTrue(shutter.waitForExistence(timeout:20))
        app.buttons["life.mode"].tap()
        expectLabel(shutter,"Bắt đầu quay")
        shutter.tap()
        expectLabel(shutter,"Dừng quay")
        sleep(4)
        shutter.tap()
        XCTAssertTrue(app.staticTexts["Phim quay chung"].waitForExistence(timeout:40))
        app.buttons["shot.close"].tap()
        XCTAssertTrue(app.buttons["life.lift"].waitForExistence(timeout:20))
        app.buttons["life.close"].tap()
        XCTAssertTrue(door.waitForExistence(timeout:20))
    }
    @MainActor func testPhotos() {
        let app = open("home.photos")
        XCTAssertTrue(app.buttons["Đổi tranh"].waitForExistence(timeout:15))
    }
    @MainActor func testNewEvent() {
        let app = open("home.add")
        XCTAssertTrue(app.textFields["Tên sự kiện"].waitForExistence(timeout:15))
    }
    @MainActor func testSentence() {
        let app = open("home.sentence")
        XCTAssertTrue(titled(app,"Nhập lịch nhanh",15))
    }
    @MainActor func testLineage() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="23"
        app.launch()
        let center=app.buttons["kin.focus"]
        XCTAssertTrue(center.waitForExistence(timeout:50))
        XCTAssertTrue(center.label.contains("Trần Minh An"))
        let next=app.buttons.matching(identifier:"kin.relative").firstMatch
        XCTAssertTrue(next.waitForExistence(timeout:15))
        next.tap()
        let changed=XCTNSPredicateExpectation(predicate:NSPredicate(format:"label CONTAINS %@", "Trần Văn Sơn"),object:center)
        XCTAssertEqual(XCTWaiter.wait(for:[changed],timeout:20),.completed)
        app.buttons["kin.addRelative"].tap()
        XCTAssertTrue(titled(app,"Thêm người thân",20))
        app.buttons["Hủy"].tap()
        XCTAssertTrue(center.waitForExistence(timeout:20))
    }
    @MainActor func testFamily() {
        let app = open("home.family")
        XCTAssertTrue(titled(app,"Lịch gia đình",15))
    }
    @MainActor func testHouse() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="124"
        app.launch()
        XCTAssertTrue(app.staticTexts["house.title"].waitForExistence(timeout:60))
        let letters=app.buttons["house.place.3"].firstMatch
        XCTAssertTrue(letters.waitForExistence(timeout:40))
        // The places sit in a row that slides sideways; the mailbox starts past its edge.
        // Dragged and held, so the row stops where the finger stops: a swipe could throw it past the button.
        for _ in 0..<5 {
            let spot=letters.frame
            if spot.minX>=0 && spot.maxX<=app.frame.maxX {break}
            let far=max(-240,min(240,app.frame.midX-spot.midX))
            let hand=app.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:app.frame.midX-far/2,dy:spot.midY))
            hand.press(forDuration:0.05,thenDragTo:hand.withOffset(CGVector(dx:far,dy:0)),withVelocity:.slow,thenHoldForDuration:0.4)
        }
        letters.tap()
        let door=app.buttons["house.open"].firstMatch
        XCTAssertTrue(door.waitForExistence(timeout:40))
        door.tap()
        XCTAssertTrue(titled(app,"Thư tương lai",40))
    }
    @MainActor func testAltar() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="124"
        app.launch()
        let altar=app.buttons["house.place.1"].firstMatch
        XCTAssertTrue(altar.waitForExistence(timeout:60))
        altar.tap()
        let picture=app.buttons["house.picture"].firstMatch
        XCTAssertTrue(picture.waitForExistence(timeout:40))
        picture.tap()
        let buddha=app.buttons["altar.AltarBuddha"].firstMatch,none=app.buttons["altar.none"].firstMatch
        XCTAssertTrue(buddha.waitForExistence(timeout:30))
        buddha.tap()
        XCTAssertTrue(buddha.isSelected)
        none.tap()
        XCTAssertTrue(none.isSelected)
        XCTAssertFalse(buddha.isSelected)
        app.buttons["altar.done"].firstMatch.tap()
        XCTAssertTrue(picture.waitForExistence(timeout:20))
    }
    /// The title is drawn by the app, so either the bar or its words may carry it.
    @MainActor private func titled(_ app:XCUIApplication,_ text:String,_ timeout:Double)->Bool {
        let stop=Date().addingTimeInterval(timeout)
        repeat {
            if app.navigationBars[text].exists || app.navigationBars.staticTexts[text].exists {return true}
            Thread.sleep(forTimeInterval:0.4)
        } while Date()<stop
        return false
    }
    /// The five tabs of the raised bar, then the search of the tools.
    @MainActor func testDock() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="0"
        app.launch()
        let calendar=app.buttons["tab.1"].firstMatch
        XCTAssertTrue(calendar.waitForExistence(timeout:60))
        // From every other tab, one tap leads back to today.
        let home=app.buttons["tab.0"].firstMatch
        let week=app.buttons["home.photos"].firstMatch
        for other in 1...4 {
            let next=app.buttons["tab.\(other)"].firstMatch
            next.tap()
            expectation(for:NSPredicate(format:"isSelected == true"),evaluatedWith:next)
            expectation(for:NSPredicate(format:"isSelected == false"),evaluatedWith:home)
            waitForExpectations(timeout:10)
            XCTAssertFalse(week.exists && week.isHittable,"tab \(other) did not open")
            home.tap()
            expectation(for:NSPredicate(format:"isSelected == true"),evaluatedWith:home)
            expectation(for:NSPredicate(format:"isHittable == true"),evaluatedWith:week)
            waitForExpectations(timeout:15)
        }
        calendar.tap()
        XCTAssertTrue(app.buttons["calendar.title"].firstMatch.waitForExistence(timeout:20))
        app.buttons["tab.2"].firstMatch.tap()
        XCTAssertTrue(app.buttons["plan.add"].firstMatch.waitForExistence(timeout:20))
        app.buttons["tab.4"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching:.any).matching(identifier:"group.open").firstMatch.waitForExistence(timeout:20))
        app.buttons["tab.3"].firstMatch.tap()
        let search=app.buttons["explore.search"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout:20))
        XCTAssertTrue(app.buttons["tab.3"].firstMatch.isSelected)
        search.tap()
        let field=app.textFields["Tìm công cụ"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout:20))
        field.tap()
        // Without accents, and by a word that is not in the title.
        field.typeText("nghi phep\n")
        let door=app.buttons["Kỳ nghỉ"].firstMatch
        XCTAssertTrue(door.waitForExistence(timeout:20))
        XCTAssertFalse(app.buttons["Thời tiết"].firstMatch.exists)
        door.tap()
        XCTAssertTrue(app.navigationBars.buttons.firstMatch.waitForExistence(timeout:20))
        // The lit tab, tapped once more, goes back to its first page.
        let explore=app.buttons["tab.3"].firstMatch
        XCTAssertTrue(explore.waitForExistence(timeout:20))
        explore.tap()
        XCTAssertTrue(app.buttons["explore.search"].firstMatch.waitForExistence(timeout:20))
        XCTAssertTrue(explore.isSelected)
    }
    /// Month to year and back, then a feast of the month.
    @MainActor func testCalendar() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="180"
        app.launch()
        let title=app.buttons["calendar.title"].firstMatch
        XCTAssertTrue(title.waitForExistence(timeout:60))
        let before=title.label
        app.buttons["calendar.next"].firstMatch.tap()
        expectation(for:NSPredicate(format:"label != %@",before),evaluatedWith:title)
        waitForExpectations(timeout:15)
        app.buttons["calendar.today"].firstMatch.tap()
        expectLabel(title,before)
        app.buttons["Năm"].firstMatch.tap()
        let march=app.buttons["calendar.month.3"].firstMatch
        XCTAssertTrue(march.waitForExistence(timeout:20))
        march.tap()
        expectation(for:NSPredicate(format:"label BEGINSWITH %@","Tháng 3,"),evaluatedWith:title)
        waitForExpectations(timeout:15)
        app.buttons["calendar.detail"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars.buttons.firstMatch.waitForExistence(timeout:20))
    }
    /// One effect off, then everything back to the standard choice.
    @MainActor func testEffects() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="183"
        app.launch()
        let leaves=app.switches["fx.leaves"].firstMatch
        XCTAssertTrue(leaves.waitForExistence(timeout:60))
        XCTAssertEqual(leaves.value as? String,"1")
        leaves.coordinate(withNormalizedOffset:CGVector(dx:0.93,dy:0.5)).tap()
        expectation(for:NSPredicate(format:"value == '0'"),evaluatedWith:leaves)
        waitForExpectations(timeout:15)
        let reset=app.buttons["fx.reset"].firstMatch
        for _ in 0..<5 where !reset.isHittable {app.swipeUp()}
        reset.tap()
        for _ in 0..<5 where !leaves.isHittable {app.swipeDown()}
        expectation(for:NSPredicate(format:"value == '1'"),evaluatedWith:leaves)
        waitForExpectations(timeout:15)
    }
    @MainActor func testLockPremium() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="40"
        app.launch()
        let widgets=app.descendants(matching:.any).matching(identifier:"life.20").firstMatch
        XCTAssertTrue(widgets.waitForExistence(timeout:45))
        for _ in 0..<4 where !widgets.isHittable {app.swipeUp()}
        widgets.tap()
        let year=app.buttons["lock.face.year"].firstMatch
        XCTAssertTrue(year.waitForExistence(timeout:25))
        for _ in 0..<3 where !year.isHittable {app.swipeUp()}
        year.tap()
        XCTAssertTrue(year.isSelected)
        app.navigationBars.buttons.firstMatch.tap()
        // The grid builds its rows as they come near, so this key may not exist before the page moves.
        XCTAssertTrue(widgets.waitForExistence(timeout:25))
        let habits=app.descendants(matching:.any).matching(identifier:"life.22").firstMatch
        for _ in 0..<5 where !(habits.exists && habits.isHittable) {app.swipeUp(velocity:.slow)}
        XCTAssertTrue(habits.waitForExistence(timeout:25))
        habits.tap()
        let cups=app.staticTexts["lock.cups"].firstMatch,drink=app.buttons["lock.drink"].firstMatch
        XCTAssertTrue(drink.waitForExistence(timeout:25))
        let before=Int(cups.label.split(separator:"/").first ?? "") ?? 0
        drink.tap()
        expectLabel(cups,"\(before+1)/8 ly")
    }
    /// Makes a moving wallpaper and puts it into Photos.
    /// From the library to one wallpaper, another style, and on to the studio with it.
    @MainActor func testLibrary() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="40"
        app.launch()
        func part(_ id:String)->XCUIElement {app.descendants(matching:.any).matching(identifier:id).firstMatch}
        let door=part("premium.library")
        XCTAssertTrue(door.waitForExistence(timeout:60))
        for _ in 0..<4 where !door.isHittable {app.swipeUp(velocity:.slow)}
        door.tap()
        let night=part("wall.shelf.1")
        XCTAssertTrue(night.waitForExistence(timeout:40))
        night.tap()
        let wall=part("wall.0")
        XCTAssertTrue(wall.waitForExistence(timeout:40))
        wall.tap()
        let style=part("craft.style.3")
        XCTAssertTrue(style.waitForExistence(timeout:40),String(app.debugDescription.replacingOccurrences(of:"\n",with:"|").prefix(3000)))
        for _ in 0..<4 where !style.isHittable {app.swipeUp(velocity:.slow)}
        style.tap()
        expectation(for:NSPredicate(format:"isSelected == true"),evaluatedWith:style)
        waitForExpectations(timeout:20)
        XCTAssertTrue(part("wall.save").exists)
        let studio=part("wall.studio")
        for _ in 0..<5 where !studio.isHittable {app.swipeUp(velocity:.slow)}
        studio.tap()
        XCTAssertTrue(part("lock.save").waitForExistence(timeout:40))
    }
    /// The live widgets: open one, change its style, close; then the new faces under the clock.
    @MainActor func testLiveWidgets() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="196"
        app.launch()
        func part(_ id:String)->XCUIElement {app.descendants(matching:.any).matching(identifier:id).firstMatch}
        let tile=part("live.tasks")
        XCTAssertTrue(tile.waitForExistence(timeout:60))
        for _ in 0..<5 where !tile.isHittable {app.swipeUp(velocity:.slow)}
        tile.tap()
        XCTAssertTrue(titled(app,"Việc hôm nay 3D",30))
        app.buttons["Đóng"].firstMatch.tap()
        XCTAssertTrue(tile.waitForExistence(timeout:30))
        app.terminate()
        app.launchEnvironment["PREVIEW_TAB"]="170"
        app.launch()
        for name in ["tasks","focus","term"] {
            let face=app.buttons["lock.face."+name].firstMatch
            XCTAssertTrue(face.waitForExistence(timeout:45))
            for _ in 0..<4 where !face.isHittable {app.swipeUp(velocity:.slow)}
            face.tap()
            XCTAssertTrue(face.isSelected)
        }
    }
    /// The widget shelf: one style for all, one calendar up close, and back.
    @MainActor func testCraft() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="196"
        app.launch()
        func part(_ id:String)->XCUIElement {app.descendants(matching:.any).matching(identifier:id).firstMatch}
        let style=part("craft.style.1")
        XCTAssertTrue(style.waitForExistence(timeout:60))
        style.tap()
        expectation(for:NSPredicate(format:"isSelected == true"),evaluatedWith:style)
        waitForExpectations(timeout:20)
        let tile=part("craft.plain")
        for _ in 0..<14 where !(tile.exists && tile.isHittable) {app.swipeUp(velocity:.slow)}
        tile.tap()
        XCTAssertTrue(titled(app,"Tháng khối nổi 3D",30))
        app.buttons["Đóng"].firstMatch.tap()
        XCTAssertTrue(tile.waitForExistence(timeout:30))
    }
    @MainActor func testLockLive() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="176"
        app.launch()
        // Another test may have left the studio on still pictures.
        let moving=app.buttons["Ảnh động"].firstMatch
        XCTAssertTrue(moving.waitForExistence(timeout:90))
        moving.tap()
        let fire=app.buttons["lock.motion.3"].firstMatch
        XCTAssertTrue(fire.waitForExistence(timeout:90),"state \(app.state.rawValue): "+String(app.debugDescription.replacingOccurrences(of:"\n",with:"|").prefix(3500)))
        fire.tap()
        expectation(for:NSPredicate(format:"isSelected == true"),evaluatedWith:fire)
        waitForExpectations(timeout:20)
        let save=app.buttons["lock.save"].firstMatch,done=app.alerts["Hình nền"].firstMatch
        let ask=XCUIApplication(bundleIdentifier:"com.apple.springboard").alerts.firstMatch
        save.tap()
        // iOS may take its time to ask for the photo library, and a busy simulator can miss a tap.
        var calm=0,taps=1,asked=false
        let stop=Date().addingTimeInterval(240)
        while !done.waitForExistence(timeout:3),Date()<stop {
            if ask.exists {
                let choices=ask.buttons
                choices.element(boundBy:choices.count-1).tap()
                asked=true;calm=0
            } else if save.exists,save.label.hasPrefix("Lưu") {
                calm+=1
                if calm>=4,taps<3,!done.exists {save.tap();taps+=1;calm=0}
            } else {calm=0}
        }
        let told=done.exists ? done.staticTexts.allElementsBoundByIndex.map{$0.label}.joined(separator:" | "):"no answer, button: "+(save.exists ? save.label:"gone")
        XCTAssertTrue(told.contains("Đã lưu ảnh động"),"\(told), taps \(taps), asked \(asked)")
    }
    @MainActor func testTetBook() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="84"
        app.launch()
        let door=app.descendants(matching:.any).matching(identifier:"tet.book").firstMatch
        XCTAssertTrue(door.waitForExistence(timeout:45))
        door.tap()
        let add=app.buttons["tet.addGift"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout:25))
        for _ in 0..<3 where !add.isHittable {app.swipeUp()}
        add.tap()
        let field=app.textFields["tet.name"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout:25))
        field.tap()
        field.typeText("ViePN")
        let save=app.buttons["tet.save"].firstMatch
        for _ in 0..<3 where !save.isHittable {app.swipeUp()}
        save.tap()
        XCTAssertTrue(app.staticTexts["ViePN"].firstMatch.waitForExistence(timeout:20))
    }
    @MainActor func testTetCard() {
        let app=XCUIApplication()
        app.launchEnvironment["PREVIEW_TAB"]="84"
        app.launch()
        let door=app.descendants(matching:.any).matching(identifier:"tet.card").firstMatch
        XCTAssertTrue(door.waitForExistence(timeout:45))
        door.tap()
        let export=app.buttons["tet.export"].firstMatch
        XCTAssertTrue(export.waitForExistence(timeout:40))
        for _ in 0..<3 where !export.isHittable {app.swipeUp()}
        export.tap()
        XCTAssertTrue(app.staticTexts["Đang dựng thiệp"].waitForExistence(timeout:30))
        app.buttons["Hủy"].firstMatch.tap()
        XCTAssertTrue(export.waitForExistence(timeout:60))
    }
}
