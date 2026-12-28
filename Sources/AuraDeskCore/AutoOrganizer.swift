import Foundation
import UniformTypeIdentifiers

/// 自动整理：按文件类型把桌面项目分组
public enum AutoOrganizer {
    public static let orderedCategoryNames = ["文档", "图片", "视频", "音频", "工程", "压缩包", "安装包", "应用", "文件夹", "其他"]

    private static let extensionMap: [String: String] = {
        var map: [String: String] = [:]
        let groups: [String: [String]] = [
            "文档": [
                "pdf", "doc", "docx", "txt", "rtf", "rtfd", "md", "markdown", "pages",
                "xls", "xlsx", "numbers", "ppt", "pptx", "key", "csv", "tsv", "epub",
                "tex", "log", "json", "xml", "yaml", "yml"
            ],
            "图片": [
                "png", "jpg", "jpeg", "heic", "heif", "gif", "tiff", "tif", "bmp", "webp",
                "svg", "psd", "ai", "sketch", "fig", "raw", "cr2", "nef", "dng", "icns",
                "avif"
            ],
            "视频": [
                "mp4", "mov", "m4v", "avi", "mkv", "webm", "flv", "wmv", "mpg", "mpeg", "ts"
            ],
            "音频": [
                "mp3", "wav", "m4a", "aac", "flac", "ogg", "aiff", "aif", "wma", "mid", "midi"
            ],
            // 工程文件：嘉立创 EDA、KiCad、Fusion 360、通用 CAD / 3D / PCB 格式
            "工程": [
                "epro", "epro2", "eprj",
                "kicad_pro", "kicad_pcb", "kicad_sch", "kicad_mod", "kicad_prl",
                "schdoc", "pcbdoc", "prjpcb", "sch", "pcb",
                "f3d", "f3z",
                "step", "stp", "iges", "igs", "stl", "3mf", "obj", "dxf", "dwg",
                "gbr", "gerber",
                "sldprt", "sldasm", "slddrw", "ipt", "iam", "idw", "fcstd"
            ],
            "压缩包": ["zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "xz", "zst"],
            "安装包": ["dmg", "pkg", "mpkg", "iso", "img", "msi", "exe"]
        ]
        for (category, exts) in groups {
            for ext in exts { map[ext] = category }
        }
        return map
    }()

    /// 按路径判断分类名
    public static func categoryName(forPath path: String) -> String {
        let lower = path.lowercased()

        // .app 优先识别为应用：既覆盖 .app 目录，也覆盖 Finder 替身 / 符号链接等非目录形式
        if lower.hasSuffix(".app") { return "应用" }

        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
        if exists && isDirectory.boolValue {
            return "文件夹"
        }

        let ext = (path as NSString).pathExtension.lowercased()
        if ext.isEmpty { return "其他" }

        if let category = extensionMap[ext] {
            return category
        }

        // 扩展名表未覆盖时，用系统 UTI 再判断一次
        if let utiCategory = categoryFromUTI(extension: ext) {
            return utiCategory
        }
        return "其他"
    }

    private static func categoryFromUTI(extension ext: String) -> String? {
        guard let type = UTType(filenameExtension: ext) else { return nil }
        if type.conforms(to: .image) { return "图片" }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return "视频" }
        if type.conforms(to: .audio) { return "音频" }
        if type.conforms(to: .archive) { return "压缩包" }
        if type.conforms(to: .applicationBundle) { return "应用" }
        if type.conforms(to: .pdf)
            || type.conforms(to: .rtf)
            || type.conforms(to: .plainText)
            || type.conforms(to: .spreadsheet)
            || type.conforms(to: .presentation)
            || type.conforms(to: .sourceCode) {
            return "文档"
        }
        return nil
    }

    /// 扫描桌面（不含隐藏文件），按分类汇总路径
    public static func buildPlan(desktopURL: URL) throws -> [(category: String, paths: [String])] {
        let urls = try FileManager.default.contentsOfDirectory(
            at: desktopURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )
        var groups: [String: [String]] = [:]
        for url in urls {
            let path = url.standardizedFileURL.path
            let category = categoryName(forPath: path)
            groups[category, default: []].append(path)
        }
        return orderedCategoryNames.compactMap { name in
            guard let paths = groups[name], !paths.isEmpty else { return nil }
            let sorted = paths.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            return (category: name, paths: sorted)
        }
    }
}