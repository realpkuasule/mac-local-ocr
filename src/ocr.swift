// ocr.swift — macOS 本地 OCR 引擎(Apple Vision 框架,零依赖)
//
// 用法:
//   ocr                      读剪贴板中的图片
//   ocr 图片.png             识别单个文件(支持拖拽)
//   ocr *.png / ocr 目录/    批量识别
//   --json                   输出 JSON(每行文本 + 归一化边界框 + 置信度)
//   --lang en                识别语言(默认 zh-Hans + en-US 混排,逗号分隔多语言)
//   --fast                   快速模式(精度略降,速度翻倍)
//   -h, --help               帮助
//
// 注意:Vision 的边界框是归一化坐标(0~1),原点在图片左下角,y 轴向上。
import Vision
import AppKit
import Foundation

// ============ 数据结构 ============
struct BBox: Codable {
    let x: Double, y: Double, w: Double, h: Double
}
struct LineOut: Codable {
    let text: String
    let confidence: Double
    let bbox: BBox
}
struct FileOut: Codable {
    let file: String
    let width: Int, height: Int
    let lines: [LineOut]
}

// ============ 参数解析 ============
var jsonOutput = false
var fastMode = false
var languages = ["zh-Hans", "en-US"]
var inputs: [String] = []

func fail(_ msg: String) -> Never {
    FileHandle.standardError.write((msg + "\n").data(using: .utf8)!)
    exit(1)
}

func printHelp() {
    print("""
    ocr — macOS 本地 OCR(Apple Vision,零依赖,图片不出本机)

    用法:
      ocr                         读剪贴板中的图片
      ocr <文件...>               识别文件(支持拖拽、通配符、目录)
      ocr <目录>                  识别目录内所有图片

    选项:
      --json         输出 JSON:每行文本 + 边界框(归一化,原点左下) + 置信度
      --lang <语言>  识别语言,逗号分隔,默认 zh-Hans,en-US(如 --lang ja)
      --fast         快速模式(精度略降,速度翻倍)
      -h, --help     显示帮助

    示例:
      ocr 截图.png
      ocr --json ~/Downloads/*.png
      screencapture -x -c && ocr      # 截图到剪贴板后直接识别
    """)
}

var args = Array(CommandLine.arguments.dropFirst())
while let arg = args.first {
    args.removeFirst()
    switch arg {
    case "--json": jsonOutput = true
    case "--fast": fastMode = true
    case "--lang":
        guard let v = args.first else { fail("--lang 需要一个值,例如 --lang en 或 --lang ja,ko") }
        args.removeFirst()
        languages = v.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
    case "-h", "--help":
        printHelp()
        exit(0)
    default:
        if arg.hasPrefix("-") && arg != "-" { fail("未知参数: \(arg)(用 -h 查看帮助)") }
        inputs.append(arg)
    }
}

// ============ 图片加载 ============
func loadCGImage(_ path: String) -> CGImage? {
    guard let img = NSImage(contentsOfFile: path),
          let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
    return cg
}

func clipboardCGImage() -> CGImage? {
    let pb = NSPasteboard.general
    for type in [NSPasteboard.PasteboardType.png, NSPasteboard.PasteboardType.tiff] {
        if let data = pb.data(forType: type),
           let img = NSImage(data: data),
           let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            return cg
        }
    }
    return nil
}

let imageExts = Set(["png", "jpg", "jpeg", "tiff", "tif", "gif", "bmp", "heic", "webp"])

func collectFiles() -> [String] {
    if inputs.isEmpty {
        return [] // 调用方处理剪贴板
    }
    var files: [String] = []
    let fm = FileManager.default
    for input in inputs {
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: input, isDirectory: &isDir) else {
            fail("文件不存在: \(input)")
        }
        if isDir.boolValue {
            if let items = try? fm.contentsOfDirectory(atPath: input) {
                for item in items.sorted() {
                    let full = (input as NSString).appendingPathComponent(item)
                    var fullIsDir: ObjCBool = false
                    if fm.fileExists(atPath: full, isDirectory: &fullIsDir),
                       !fullIsDir.boolValue,
                       imageExts.contains((full as NSString).pathExtension.lowercased()) {
                        files.append(full)
                    }
                }
            }
        } else {
            files.append(input)
        }
    }
    return files
}

// ============ OCR ============
func recognize(_ cg: CGImage) -> [VNRecognizedTextObservation] {
    let request = VNRecognizeTextRequest()
    request.recognitionLanguages = languages
    request.recognitionLevel = fastMode ? .fast : .accurate
    request.usesLanguageCorrection = true
    let handler = VNImageRequestHandler(cgImage: cg, options: [:])
    do {
        try handler.perform([request])
    } catch {
        fail("识别失败: \(error)")
    }
    return request.results ?? []
}

func process(_ cg: CGImage, label: String) -> FileOut {
    let observations = recognize(cg)
    let lines = observations.compactMap { obs -> LineOut? in
        guard let candidate = obs.topCandidates(1).first else { return nil }
        let b = obs.boundingBox
        return LineOut(
            text: candidate.string,
            confidence: Double(candidate.confidence),
            bbox: BBox(x: Double(b.origin.x), y: Double(b.origin.y), w: Double(b.size.width), h: Double(b.size.height))
        )
    }
    return FileOut(file: label, width: cg.width, height: cg.height, lines: lines)
}

// ============ 主流程 ============
var results: [FileOut] = []

if inputs.isEmpty {
    guard let cg = clipboardCGImage() else {
        fail("剪贴板中没有图片(先截图复制,或指定文件: ocr <图片路径>)")
    }
    results.append(process(cg, label: "clipboard"))
} else {
    let files = collectFiles()
    if files.isEmpty {
        fail("没有找到可识别的图片文件(支持: png/jpg/jpeg/tiff/gif/bmp/heic/webp)")
    }
    results = files.map { path in
        guard let cg = loadCGImage(path) else {
            fail("无法读取图片: \(path)")
        }
        return process(cg, label: path)
    }
}

if jsonOutput {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    let data = try! encoder.encode(results)
    print(String(data: data, encoding: .utf8)!)
} else {
    let multi = results.count > 1
    for r in results {
        if multi { print("── \(r.file) ──") }
        for line in r.lines { print(line.text) }
        if multi { print("") }
    }
}
