import XCTest
@testable import AuraDeskCore

final class AutoOrganizerTests: XCTestCase {

    func testCategoryClassification() {
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/a.pdf"), "文档")
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/a.PDF"), "文档")
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/photo.PNG"), "图片")
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/movie.mov"), "视频")
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/song.flac"), "音频")
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/archive.zip"), "压缩包")
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/installer.dmg"), "安装包")
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/readme.unknownext"), "其他")
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/noext"), "其他")
        // Finder 替身（普通文件）但扩展名为 .app，也应归入应用
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/豆包.app"), "应用")
        // 嘉立创 EDA / CAD 工程文件
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/5G通信壳-PCB.epro2"), "工程")
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/模型.step"), "工程")
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: "/tmp/结构.f3d"), "工程")
    }

    func testBuildPlanOnTempDirectory() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("auradesk-tests-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        try "hello".write(to: root.appendingPathComponent("note.txt"), atomically: true, encoding: .utf8)
        try Data([0x89, 0x50]).write(to: root.appendingPathComponent("pic.png"))
        try Data([0x50, 0x4b]).write(to: root.appendingPathComponent("bundle.zip"))
        try Data([0x01]).write(to: root.appendingPathComponent("noext"))
        try Data([0x01]).write(to: root.appendingPathComponent(".hidden"))
        try fm.createDirectory(at: root.appendingPathComponent("项目资料"), withIntermediateDirectories: true)
        try fm.createDirectory(at: root.appendingPathComponent("Demo.app"), withIntermediateDirectories: true)
        // Finder 替身文件：扩展名是 .app，但实际不是目录
        try Data([0x01]).write(to: root.appendingPathComponent("替身.app"))
        try Data([0x02]).write(to: root.appendingPathComponent("5G通信壳-PCB.epro2"))

        let plan = try AutoOrganizer.buildPlan(desktopURL: root)
        let names = plan.map { $0.category }
        XCTAssertEqual(names, ["文档", "图片", "工程", "压缩包", "应用", "文件夹", "其他"])

        let byName = Dictionary(uniqueKeysWithValues: plan.map { ($0.category, $0.paths) })
        XCTAssertEqual(byName["文档"]?.count, 1)
        XCTAssertEqual(byName["文档"]?.first?.hasSuffix("note.txt"), true)
        XCTAssertEqual(byName["工程"]?.count, 1)
        XCTAssertEqual(byName["工程"]?.first?.hasSuffix("5G通信壳-PCB.epro2"), true)
        XCTAssertEqual(byName["应用"]?.count, 2)
        XCTAssertEqual(byName["应用"]?.contains(where: { $0.hasSuffix("Demo.app") }), true)
        XCTAssertEqual(byName["应用"]?.contains(where: { $0.hasSuffix("替身.app") }), true)
        XCTAssertEqual(byName["文件夹"]?.first?.hasSuffix("项目资料"), true)
        XCTAssertEqual(byName["其他"]?.first?.hasSuffix("noext"), true)
        // 隐藏文件不参与整理
        XCTAssertEqual(byName.values.flatMap { $0 }.contains(where: { $0.hasSuffix(".hidden") }), false)
    }

    func testCategoryOfDirectories() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("auradesk-dir-tests-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        let folder = root.appendingPathComponent("普通文件夹")
        let app = root.appendingPathComponent("工具.app")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try fm.createDirectory(at: app, withIntermediateDirectories: true)

        XCTAssertEqual(AutoOrganizer.categoryName(forPath: folder.path), "文件夹")
        XCTAssertEqual(AutoOrganizer.categoryName(forPath: app.path), "应用")
    }
}