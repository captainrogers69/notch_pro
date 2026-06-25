import XCTest
@testable import NotchPro

@MainActor
final class FileShelfWidgetTests: XCTestCase {

    func test_initialState_isEmpty() {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        XCTAssertTrue(widget.items.isEmpty)
    }

    func test_addItem_addsToList() {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        let item = FileShelfItem(id: UUID(), url: URL(fileURLWithPath: "/tmp/a.txt"), name: "a.txt")
        widget.addItem(item)
        XCTAssertEqual(widget.items.count, 1)
        XCTAssertEqual(widget.items.first?.name, "a.txt")
    }

    func test_addItem_exceedsCapacity_dropsOldest() {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        for i in 0..<11 {
            widget.addItem(FileShelfItem(id: UUID(), url: URL(fileURLWithPath: "/tmp/\(i).txt"), name: "\(i).txt"))
        }
        XCTAssertEqual(widget.items.count, 10)
        XCTAssertEqual(widget.items.last?.name, "10.txt")
        XCTAssertNil(widget.items.first(where: { $0.name == "0.txt" }), "oldest item should be dropped")
    }

    func test_removeItem_removesFromList() {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        let item = FileShelfItem(id: UUID(), url: URL(fileURLWithPath: "/tmp/b.txt"), name: "b.txt")
        widget.addItem(item)
        widget.removeItem(id: item.id)
        XCTAssertTrue(widget.items.isEmpty)
    }

    func test_fileDropped_event_addsItem() async {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        widget.activate()
        await Task.yield()

        let item = FileShelfItem(id: UUID(), url: URL(fileURLWithPath: "/tmp/c.txt"), name: "c.txt")
        bus.publish(.fileDropped(item))

        let deadline = Date().addingTimeInterval(1.0)
        while widget.items.isEmpty && Date() < deadline {
            await Task.yield()
        }
        XCTAssertEqual(widget.items.first?.name, "c.txt")
    }

    func test_widgetID_isFileShelf() {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        XCTAssertEqual(widget.id, .fileShelf)
    }

    func test_deactivate_doesNotCrash() {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        widget.activate()
        widget.deactivate()
    }
}
