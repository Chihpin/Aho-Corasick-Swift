# Aho-Corasick-Swift 升级到本机最新 Swift 工具链规划

| 项目 | 内容 |
| --- | --- |
| 文档状态 | 已实施（2026-12-31 完成阶段 1–3 的代码与文档改动；CI 迁移、发布与 CocoaPods 验证待办，见第 10 节） |
| 日期 | 2026-12-31 |
| 代码基线 | `master` @ `d48e7b4`（fork：`Chihpin/Aho-Corasick-Swift`） |
| 目标工具链 | Swift 6.4.4 / Xcode 27.3（27C47）/ iOS SDK 27.3 |
| 目标语言模式 | Swift 6（Xcode `SWIFT_VERSION = 6.0`） |
| 支持平台 | iOS 15.0+；macOS 13.0+（经 SwiftPM） |
| 影响范围 | 库源码、`Package.swift`、Xcode 工程、podspec、CI、README / CHANGELOG |

## 1. 结论摘要

升级可行，源码层面改动很小，主要工作量在工程配置、分发与验证。

- 当前无法构建的三个直接原因：
  1. `Package.swift` 只有 5 行且没有声明 tools-version，SwiftPM 按 3.1.0 处理，被 Swift 6.4 工具链直接拒绝；同时没有声明任何 target / product。
  2. Xcode 工程仍设置 `SWIFT_VERSION = 3.0`，Xcode 27.3 已不支持（仅支持 4.0 / 4.2 / 5.0 / 6.0）。
  3. 工程部署目标仍为 iOS 10.0，而 Xcode 27.3 支持的最低部署目标是 iOS 15.0。
- 源码切到 Swift 6 语言模式只有一类编译错误：`TrieOptions` 的 5 个静态选项属性因类型未遵循 `Sendable` 而报并发安全错误（`Source/Extensions/StringExtensions.swift:10-14`）。
- 在临时副本中只做最小改动（清单见第 5 节）后：Swift 6 模式下 `swift build -Xswiftc -warnings-as-errors` 通过，32 个 XCTest 用例全部通过；Xcode 工程在覆盖 `SWIFT_VERSION=5.0`、`IPHONEOS_DEPLOYMENT_TARGET=15.0` 后构建成功，覆盖为 `SWIFT_VERSION=6.0` 时只出现上述同一组错误。
- 隐藏的升级面：podspec 的 iOS 8.0 下限、已失效的 Travis CI（Xcode 10 / iOS 12）、未安装在本机的 CocoaPods，以及若干应在后续单独处理的并发、排序与 Unicode 风险。
- 预估工作量：必须项约 1–2 人日；可选的并发与正确性加固另计 1–2 人日。
- 分发与平台口径（已确认）：Swift Package Manager 作为一等支持渠道（product `AhoCorasick`，`swift-tools-version: 6.4`）；iOS 最低 15.0；macOS 经 SwiftPM 支持，最低 13.0（源码仅依赖 Foundation，已在 macOS 宿主机完成构建与 32 个测试验证）。README 已按“只增不改”方式补充 Requirements、Installation、Supported Platforms 三节。

> 说明：第 3–5 节的基线探测在 `/tmp` 临时副本中完成；实施结果与最终验证见第 10 节。

## 2. 目标与非目标

### 2.1 本次升级的目标

1. 使用本机最新工具链（Swift 6.4.4 / Xcode 27.3）可以构建并测试本库。
2. 采用 Swift 6 语言模式与 `swift-tools-version: 6.4`，构建无警告（至少 CI 中可开启 warnings-as-errors）。
3. 保持公开 API 与现有匹配语义不变；除平台下限提升外，只做增量 API 改进（如把 `TrieOptions` 的选项常量公开）。
4. 将 Swift Package Manager 作为一等分发渠道（`Package.swift` + README 安装说明，product 名 `AhoCorasick`），并保留 Xcode 工程；如仍使用 CocoaPods，则同步修正 podspec（iOS 15.0）并在有 pod 的环境验证。
5. 更新 CI、README 与 CHANGELOG，明确新的最低工具链与系统要求。
6. README 只做增量补充：新增 Requirements、Installation、Supported Platforms 三节，不改写原有 Introduction、Usage、License、Credits 内容。

### 2.2 不在本次范围内

- 算法重写、性能优化或内存布局调整。
- 为 `Trie` / `State` 承诺 `Sendable` 并发安全（需要先冻结 `State` 的可变公开接口，建议单独评审）。
- 修复匹配结果的非确定性排序、`onlyDelimited` 的 Unicode 边界计量问题（均属行为变更，建议另开 PR）。
- 迁移到 Swift Testing、扩展到 iOS/macOS 之外的平台或二进制分发。
- 大规模升级 Xcode 工程格式（`objectVersion = 46`、`LastUpgradeCheck = 0800`）——可与功能升级分开，避免 pbxproj 产生不可审阅的大 diff。

## 3. 现状盘点

### 3.1 本机工具链

| 项 | 实测值 |
| --- | --- |
| Swift | Apple Swift 6.4.4（swiftlang-6.4.4.3.6 clang-2100.5.3.3），target `arm64-apple-macosx27.2.0` |
| Xcode | 27.3（27C47） |
| 系统 | macOS 27.2.1（26B131） |
| SDK | iOS 27.3 / iOS Simulator 27.3 / macOS 27.3 |
| 支持的 iOS 部署目标 | 15.0 – 27.3 |
| 可用模拟器 | iOS 27.3：iPhone 18 Pro、iPhone 18 Pro Max、iPhone Duo、iPhone 17e、iPhone 17、iPhone Air、iPad 等 |
| 其他工具 | `xcodegen` 可用；`pod`（CocoaPods）、`swiftlint`、`xcpretty` 未安装；系统 Ruby 2.6.10 |

### 3.2 仓库结构与模块职责

| 路径 | 职责 | 与升级相关的观察 |
| --- | --- | --- |
| `Source/Trie/Trie.swift` | `Trie`、`TrieBuilder`；建树、失败指针、`parse` / `firstMatch` / `containsMatch` / `tokenize` | 私有 `add` 在嵌套 `TrieBuilder` 中被调用；`Trie` 含引用类型 `State` 图 |
| `Source/Trie/State.swift` | 状态节点、转移表、`emits: Set<String>`、`failure` | `public class` 且属性/`addEmit` 公开可变，影响 `Sendable` 与线程安全结论 |
| `Source/Trie/TrieConfig.swift` | 五个匹配选项的存储 | 字段为 internal，外部只能经 builder 配置 |
| `Source/Trie/Emit.swift` | 匹配结果（`start` / `end` / `keyword`），`Interval` + `Equatable` + `CustomStringConvertible` | 相等性来自 `Interval.swift` 的全局 `==`，只比较 `start`/`end` |
| `Source/Trie/Token.swift`、`MatchToken.swift`、`FragmentToken.swift` | `tokenize` 的结果模型 | Swift 5.7+ 可用 `any Token` 拼写（非必需） |
| `Source/Interval/Interval.swift` | `Interval` 协议、重叠判断、全局 `==` / `<`、`hashValue` | `hashValue` 已废弃（唯一废弃警告）；`hashValue` 只做 `start % 100 + end % 100` |
| `Source/Interval/IntervalNode.swift`、`IntervalTree.swift` | 区间树与重叠消除 | `positionSorter` 使用非严格比较 `<=`；`Set` 转数组后排序 |
| `Source/Extensions/StringExtensions.swift` | `TrieOptions`、`String.removingDiacritics / parse / find` | Swift 6 的 5 个编译错误集中在此 |
| `Source/Extensions/CharacterExtensions.swift` | 单字符小写/去音调、词边界判断 | `NSRange` 长度用 `string.count`（字符数）而非 UTF-16 长度 |
| `Source/Extensions/IntervalArrayExtensions.swift` | 区间中位数 | 无升级阻塞 |
| `Tests/AhoCorasickTests.swift` | 32 个同步 XCTest 用例 | 覆盖基础匹配、重叠、大小写、音调、TR#29、Unicode、HTML 等 |
| `Package.swift` | SwiftPM 清单 | 仅 `name`，无 tools-version / products / targets / platforms |
| `Aho-Corasick-Swift.xcodeproj` | Xcode 工程（target `AhoCorasick`、`AhoCorasickTests`，scheme `Aho-Corasick-Swift`） | 见 3.4 |
| `Aho-Corasick.podspec` | CocoaPods 描述 | `version = 2.0`、`ios.deployment_target = 8.0`、`source_files = Source/**/*.swift` |
| `.travis.yml` | 旧 CI | `osx_image: xcode10`、`iphonesimulator12.0`、`iPhone 7 Plus` |
| `Source/Aho-Corasick-Swift.h`、`Source/Info.plist`、`Tests/Info.plist` | 工程元数据 / 旧 umbrella header | 非 Swift 源文件，需在 SwiftPM 中排除；`CFBundleShortVersionString` 为 1.0，与 podspec 的 2.0 不一致 |
| `README.md` | 使用文档（Introduction / Usage / License / Credits） | 原先没有 Requirements、Installation、Supported Platforms 章节；已按“只增不改”原则新增三节（见 5.6） |

### 3.3 构建基线实测

以下探测均在隔离的 `/tmp` 副本中进行，未改动仓库文件。

| 场景 | 结果 |
| --- | --- |
| 仓库内直接 `swift build` / `swift test` | 失败：`package 'package.swift' is using Swift tools version 3.1.0 which is no longer supported` |
| 临时最小 `Package.swift`（tools 6.4、`Source` 与 `Tests` 两个 target、Swift 5 语言模式、iOS 15 / macOS 13） | 构建成功；32 个测试全部通过；警告：3 条 public extension 中冗余 `public`、1 条 `hashValue` 废弃、1 条清单中 `.iOS(.v12)` 废弃 |
| 同上，改写为 Swift 6 语言模式 | 构建失败：`TrieOptions` 的 5 个静态属性报 `not concurrency-safe because non-'Sendable' type 'TrieOptions'`；另有上述 4 条源码警告 |
| 在 Swift 6 模式下应用最小修复（第 5.2 节）并把清单改为 `.iOS(.v15)` | `swift build -Xswiftc -warnings-as-errors` 通过；`swift test` 32/32 通过 |
| 未改动的 Xcode 工程（临时副本）构建 iOS Simulator | 失败：`SWIFT_VERSION '3.0' is unsupported, supported versions are: 4.0, 4.2, 5.0, 6.0`；`IPHONEOS_DEPLOYMENT_TARGET is set to 10.0, but the range of supported deployment target versions is 15.0 to 27.3.x` |
| 同一工程覆盖 `SWIFT_VERSION=5.0`、`IPHONEOS_DEPLOYMENT_TARGET=15.0` 构建 | `BUILD SUCCEEDED`，仅有 4 类既有警告 |
| 同一工程覆盖 `SWIFT_VERSION=6.0`、`IPHONEOS_DEPLOYMENT_TARGET=15.0` 构建 | `BUILD FAILED`，错误仍为 `StringExtensions.swift:10-14` 的 5 个 `TrieOptions` 并发安全错误 |
| `pod` 可用性 | 本机未安装 CocoaPods，`pod lib lint` 当前无法执行 |

### 3.4 当前关键工程配置

| 配置 | 当前值 | 位置 |
| --- | --- | --- |
| `IPHONEOS_DEPLOYMENT_TARGET` | `10.0` | `Aho-Corasick-Swift.xcodeproj/project.pbxproj:349`、`:396` |
| `SWIFT_VERSION`（AhoCorasick，Debug / Release） | `3.0` | `project.pbxproj:423`、`:442` |
| `SWIFT_VERSION`（AhoCorasickTests，Debug / Release） | `3.0` | `project.pbxproj:454`、`:466` |
| `DEFINES_MODULE` | `YES` | target 构建配置中 |
| Swift 迁移 / 项目格式标记 | `LastSwiftMigration = 0800`、`LastUpgradeCheck = 0800`、`objectVersion = 46` | `project.pbxproj:219`、`:224`、`:6` |
| podspec | `version = 2.0`、`s.ios.deployment_target = '8.0'`、`s.source_files = 'Source/**/*.swift'` | `Aho-Corasick.podspec:3`、`:15`、`:16` |
| podspec 的 homepage / source | 仍指向上游 `fpg1503/Aho-Corasick-Swift` | `Aho-Corasick.podspec:12`、`:14` |
| 版本号元数据 | `Source/Info.plist` 中为 1.0；`CHANGELOG.md` 无发布条目 | `Source/Info.plist:17-19`、`CHANGELOG.md` |

git 历史显示 fork 合入了上游的 Swift 4 迁移提交（`2f62ca5`、`d48e7b4`），但 Xcode 构建配置没有同步提升，形成“源码已是 Swift 4 语法、工程仍按 Swift 3.0 编译”的错位。

## 4. 源码评估：升级需要处理什么

### 4.1 必须修复（阻塞 Swift 6 编译）

`Source/Extensions/StringExtensions.swift:3-14`：

- `TrieOptions` 是 `OptionSet`，只含 `let rawValue: Int`，但未声明 `Sendable`。Swift 6 语言模式下，其 5 个静态常量属性被视为可能的共享可变全局状态，全部报错。
- 修复：声明 `public struct TrieOptions: OptionSet, Sendable`。这是安全且无行为变化的：`rawValue` 是不可变 `Int`。
- 同时建议把这 5 个静态常量由 internal 改为 `public static let`。它们当前在公共类型上却是 internal，导致外部调用 `String.find(substrings:options:)` 时无法使用具名选项（只能传 `[]` 或用 `rawValue` 自建）。这是纯增量 API 修正，不破坏现有调用。

### 4.2 建议在本次清理的警告

1. **冗余 `public`**（3 条）：`Source/Extensions/StringExtensions.swift:29`、`:33`、`:37` 位于 `public extension String` 内，去掉方法前的 `public` 即可，可见性不变。
2. **废弃的 `hashValue`**（1 条）：`Source/Interval/Interval.swift:36-38` 的自定义 `hashValue` 已废弃。改为实现 `hash(into:)`：
   - 只组合 `start` 与 `end`，与现有全局 `==`（`Interval.swift:30-33` 只比较 `start`/`end`）保持一致。
   - **不要顺手把 `keyword` 加入哈希**：`Emit` 的相等性目前忽略 `keyword`（`Source/Trie/Emit.swift:13` 依赖全局 `==`），若哈希包含 `keyword` 会违反 `Hashable` 契约。是否把 `keyword` 纳入相等性属于独立的行为/API 决策，需要同时审查 `Set<Emit>`、`IntervalTree.removeOverlaps` 与去重逻辑。
   - 哈希实现变化会改变 `Set` 的遍历顺序（原本也不是稳定 API），不应依赖；本次探测中 32 个测试仍全部通过。
3. 清单中平台下限的废弃警告：改为 `.iOS(.v15)` 后消失。

### 4.3 Swift 6 并发语义审计（建议独立阶段）

- 编译通过不等于类型可跨并发域传递。`Trie` 是 `struct`，但内部持有引用类型 `State` 图；`State` 是 `public class`，`failure`、`emits` 以及 `addEmit` 都可能被外部修改（`State.swift:9-10`、`:40-49`）。
- `parse` / `firstMatch` / `containsMatch` 在 `build()` 完成后只读；从实现上看共享只读 `Trie` 没有写冲突，但当前公开 API 无法让编译器证明这一点。
- 如希望库对外承诺 `Sendable`，建议先做结构化重构：冻结 `State` 的构建后可变性（内部可变 / `private(set)` / 移除或收窄公开的 `addEmit`、`addState`），再让 `Trie`、`Emit`、`Token` 系列、`TrieConfig`、`TrieOptions` 显式遵循 `Sendable`，并用跨 actor 测试验证。
- 本次升级**不建议**用 `@unchecked Sendable` 换取编译通过；也不建议把 `Trie` 标为 `Sendable` 而不冻结 `State`。在 README 中明确“跨线程共享需调用方同步”是当前版本的诚实表述。
- 注意值语义：复制一个 `Trie` 会共享同一棵 `State` 图；当前 `add` 为 private、`build()` 后不再增删状态，因此现状可用，但重构时要保持这一不变量。

### 4.4 既有正确性 / 可维护性风险（不阻塞升级，建议另开任务）

| 风险 | 位置 | 说明与建议 |
| --- | --- | --- |
| 匹配顺序非确定 | `State.swift:10`（`Set<String>`）、`Trie.swift:133-144`（遍历 Set 返回首个）、`IntervalTree.swift:9-11`、`:36-38`（`Set` 后排序，且 `positionSorter` 用 `<=`） | 同一结束位置多个关键字时顺序取决于 Set 哈希；`<=` 不满足 `sorted(by:)` 的严格弱序要求。测试文件中被注释掉的 `testUshersFirstMatch`（`Tests/AhoCorasickTests.swift:127-139`）已注明该问题。Hash 实现从旧 `hashValue` 迁移到 `hash(into:)` 后，同位置排序可能更易暴露。建议单独提交：关键字稳定排序、严格比较器、恢复测试。 |
| Unicode 词边界计量 | `CharacterExtensions.swift:22` | `NSRange(location: 0, length: string.count)` 中 `NSRange` 长度按 UTF-16 码元计，`string.count` 是字素簇数量；对非 BMP 字符、组合字符可能截断。建议增加测试并改为 `(string as NSString).length` 或使用现代 Unicode API。 |
| 大小写/去音调是单字符近似 | `CharacterExtensions.swift:4-14` | `Character.lowercased()` 只取 `String.lowercased().first`，遇到会展开为多个字符的映射时行为受 ICU 版本影响。现有测试在 6.4.4 上通过；建议对特殊字符做差分测试。 |
| 强制解包 | `Trie.swift:185-188`、`:205`、`:212-213` | `failure!`、`currentState!` 等依赖失败指针不变量；可加 `precondition` 或重构，非本次必需。 |
| 文档滞后 | `README.md` | 示例 API 与当前实现大体一致，但没有说明 Swift 6 / iOS 15 要求，也没有说明 `Trie` 的线程使用约定；升级后同步更新。 |
| 旧 umbrella header | `Source/Aho-Corasick-Swift.h` | 以 `#import <UIKit/UIKit.h>` 开头，与纯 Foundation 的实现无关；CocoaPods 的 `source_files` 已排除 `.h`，SwiftPM 也应排除，后续可决定是否删除。 |

### 4.5 公开 API 约束

升级过程中应保持以下公开符号可用（除平台下限外不做破坏性变更）：`Trie`、`Trie.TrieBuilder`、`TrieConfig`、`Emit`、`State`（虽然不直接由 `Trie` 返回，但当前是 public）、`Token`、`MatchToken`、`FragmentToken`、`TrieOptions`、`Interval`、`IntervalTree`、`IntervalNode`，以及 `String` 上的扩展方法。`TrieOptions` 的 5 个具名静态选项从 internal 改为 public 属于新增 API。

若后续为了 `Sendable` 收窄 `State` 的公开面，需要单独作为破坏性变更评估并升级主版本号。

## 5. 目标配置与建议改动

### 5.1 `Package.swift`（已验证可用的最小清单）

```swift
// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Aho-Corasick",
    platforms: [.iOS(.v15), .macOS(.v13)],
    products: [
        .library(name: "AhoCorasick", targets: ["AhoCorasick"])
    ],
    targets: [
        .target(
            name: "AhoCorasick",
            path: "Source",
            exclude: ["Info.plist", "Aho-Corasick-Swift.h"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "AhoCorasickTests",
            dependencies: ["AhoCorasick"],
            path: "Tests",
            exclude: ["Info.plist", "CheckCocoaPodsQualityIndexes.rb"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        )
    ]
)
```

要点：

- 保留 `Source/`、`Tests/` 目录名，用 `path:` 显式指定，避免移动文件与改动 pbxproj。
- target 名必须为 `AhoCorasick`，与现有 `@testable import AhoCorasick` 及 Xcode target 名一致；product 名也为 `AhoCorasick`，对应 Xcode 生成的 `AhoCorasick.framework`。
- SPM 消费者引用方式：`.product(name: "AhoCorasick", package: "Aho-Corasick-Swift")`。package identity 取自仓库 URL 的最后一段（`Aho-Corasick-Swift`），与清单的 `name: "Aho-Corasick"` 不同，README 示例必须写对。
- 使用 `swiftLanguageMode(.v6)` 作为 target 设置；也可在包级改用 `swiftLanguageModes: [.v6]`，二选一并保持 SwiftPM / Xcode 结果一致。
- `platforms` 中 `.iOS(.v15)` 与 Xcode 强制下限一致；`.macOS(.v13)` 同时是 macOS 支持的最低版本——源码只依赖 Foundation，已在 macOS 宿主机上完成构建与 32 个测试验证。macOS 支持仅通过 SwiftPM（源码）分发，不包含在 Xcode iOS 工程与 podspec 中，README 的 Supported Platforms 表需与此一致。
- `swift-tools-version: 6.4` 意味着清单只能被 Swift 6.4 及以上工具链解析。若需兼容更旧 Xcode，可改用较低 tools-version，但这与“使用本机最新 Swift”目标不一致，需作为决策项（见第 8 节）。

### 5.2 源码最小改动

`Source/Extensions/StringExtensions.swift`：

```diff
-public struct TrieOptions: OptionSet {
+public struct TrieOptions: OptionSet, Sendable {
     public let rawValue: Int

     public init(rawValue: Int) {
         self.rawValue = rawValue
     }

-    static let removeOverlaps       = TrieOptions(rawValue: 1 << 0)
-    static let onlyDelimited        = TrieOptions(rawValue: 1 << 1)
-    static let caseInsensitive      = TrieOptions(rawValue: 1 << 2)
-    static let diacriticInsensitive = TrieOptions(rawValue: 1 << 3)
-    static let stopOnHit            = TrieOptions(rawValue: 1 << 4)
+    public static let removeOverlaps       = TrieOptions(rawValue: 1 << 0)
+    public static let onlyDelimited        = TrieOptions(rawValue: 1 << 1)
+    public static let caseInsensitive      = TrieOptions(rawValue: 1 << 2)
+    public static let diacriticInsensitive = TrieOptions(rawValue: 1 << 3)
+    public static let stopOnHit            = TrieOptions(rawValue: 1 << 4)
     // ...
 }

 public extension String {
-    public func removingDiacritics() -> String {
+    func removingDiacritics() -> String {
         return folding(options: .diacriticInsensitive, locale: nil)
     }

-    public func parse(with trie: Trie) -> [Emit] {
+    func parse(with trie: Trie) -> [Emit] {
         return trie.parse(text: self)
     }

-    public func find(substrings: [String], options: TrieOptions = []) -> [Emit] {
+    func find(substrings: [String], options: TrieOptions = []) -> [Emit] {
         // ...
     }
 }
```

`Source/Interval/Interval.swift`：

```diff
 extension Interval {
-    public var hashValue: Int {
-        return start % 100 + end % 100
+    public func hash(into hasher: inout Hasher) {
+        hasher.combine(start)
+        hasher.combine(end)
     }
 }
```

说明：`public extension String` 内去掉 `public` 后成员仍为 public；`hash(into:)` 保持 `public` 以满足协议见证的可见性。以上改动已在临时副本中验证：Swift 6 模式、warnings-as-errors 构建通过，32 个测试通过。

### 5.3 Xcode 工程调整

| 设置 | 目标值 | 说明 |
| --- | --- | --- |
| `IPHONEOS_DEPLOYMENT_TARGET` | `15.0`（项目级，Debug / Release 都改） | Xcode 27.3 允许的最低值；改后 podspec 同步 |
| `SWIFT_VERSION`（AhoCorasick） | Debug / Release 均为 `6.0` | Xcode 27.3 不识别 6.4 作为 SWIFT_VERSION；6.0 即 Swift 6 语言模式，编译器仍为 6.4.4 |
| `SWIFT_VERSION`（AhoCorasickTests） | Debug / Release 均为 `6.0` | 与库保持一致 |
| `SWIFT_STRICT_CONCURRENCY` | `complete`（可显式写出） | Swift 6 语言模式默认即完整检查；显式写出便于审阅 |
| `SWIFT_TREAT_WARNINGS_AS_ERRORS` | 本地可关；CI 中建议开 | 防止新工具链警告回退 |

建议的迁移顺序（与第 6 节阶段对应）：先把工程与 SwiftPM 都调到 Swift 5 语言模式并让测试通过，再切换到 `6.0`。这样任何失败都能明确归因于“语言模式迁移”而不是“构建系统/部署目标变化”。虽然本仓库在 Swift 6 模式下只剩 5 个已知错误，两步法成本很低。

不要在同一提交里使用 Xcode 的 “Update to recommended settings” 整体重写工程；`objectVersion`、`LastUpgradeCheck`、`LastSwiftMigration` 等格式升级可单独提交并单独评审。

### 5.4 podspec 与版本元数据

- `s.ios.deployment_target = '15.0'`（由 8.0 提升；这是对 CocoaPods 用户的破坏性平台变更）。
- 版本号建议按语义化版本升级：若 fork 对外发布，建议 `3.0.0`（最低系统与工具链要求提升）；仅内部使用可按团队约定。同步更新 `s.version`、`CHANGELOG.md`、`Source/Info.plist` 的 `CFBundleShortVersionString`（当前为 1.0，与 podspec 的 2.0 不一致）。
- 若 CocoaPods 仍在使用：设置 `s.swift_versions = ['6.0']`（若所用 CocoaPods 版本不识别 6.0，改为声明 `5.0` 并确认实际以 Xcode 27.3 / Swift 6 模式编译通过）。本地没有安装 `pod`，必须在有 CocoaPods 的环境或 CI 中执行 `pod lib lint` 验证，不能凭规划文档宣称通过。
- 若从本 fork 发布 pod，把 `s.homepage`、`s.source` 指向 fork 地址，而不是上游 `fpg1503/Aho-Corasick-Swift`。
- `s.source_files = 'Source/**/*.swift'` 保持不变，旧 `.h` 不会被 pod 收录。

### 5.5 CI、README、CHANGELOG

- `.travis.yml` 针对 Xcode 10、iOS 12 与 iPhone 7 Plus，早已不可用：新增 `.github/workflows/ci.yml`（或团队现有 CI），使用带 Xcode 27.3 的 macOS runner，运行 SwiftPM 构建/测试与 Xcode Debug/Release 构建；视需要运行 `pod lib lint`。GitHub 托管 runner 是否已提供 Xcode 27.3 需在实施时确认，必要时使用自托管 runner。之后删除 `.travis.yml` 或明确标记为废弃。
- README（已按“只增不改”执行，细节见 5.6）：在 Introduction 与 Usage 之间新增 Requirements、Installation、Supported Platforms 三节；原有 Introduction、Usage、License、Credits 文字与旧徽章保持不变，旧徽章的更新另行评估。
- CHANGELOG：记录 `Package.swift` 修复、Swift 6 语言模式、最低平台提升、`TrieOptions` 公开选项常量、`hash(into:)` 迁移、CI 迁移。

### 5.6 Swift Package Manager 支持与 README 新增内容

SwiftPM 是正式支持的分发方式。README 已新增以下三节（插入在 Introduction 与 Usage 之间，原有文字未改动）：

- `## Requirements`：iOS 15.0+ / macOS 13.0+，Swift 6.4+ / Xcode 27.3+，Swift Package Manager 或 CocoaPods。
- `## Installation`：Swift Package Manager 与 CocoaPods 两种安装方式。
- `## Supported Platforms`：平台、最低版本与可用集成方式对照表。

SPM 消费者用法（与 README 一致）：

```swift
dependencies: [
    .package(url: "https://github.com/Chihpin/Aho-Corasick-Swift.git", from: "3.0.0")
],
targets: [
    .target(
        name: "YourTarget",
        dependencies: [
            .product(name: "AhoCorasick", package: "Aho-Corasick-Swift")
        ]
    )
]
```

平台矩阵（README、`Package.swift`、podspec 与 Xcode 工程必须一致）：

| 平台 | 最低版本 | 支持的集成方式 | 依据 |
| --- | --- | --- | --- |
| iOS | 15.0 | Swift Package Manager、CocoaPods、Xcode 工程 | Xcode 27.3 允许的最低部署目标；`Package.swift` 使用 `.iOS(.v15)`，podspec 与 Xcode 工程同步提升到 15.0 |
| macOS | 13.0 | Swift Package Manager（源码） | 源码只依赖 Foundation；临时副本以 `.macOS(.v13)` 为下限在 macOS 宿主机构建并通过 32 个测试；Xcode 工程与 podspec 仍为 iOS-only |

版本与发布一致性：README 中的 `from: "3.0.0"` 与 pod 的 `~> 3.0` 对应阶段 3 计划发布的 `3.0.0`；发布前必须打 `3.0.0` tag，并同步更新 podspec、`Info.plist`、CHANGELOG 中的版本号。如果最终版本号不同，README 示例必须同步修改。在阶段 1、2 落地前，README 的 SPM 安装说明尚不可实际使用（`Package.swift` 仍待重写）。

## 6. 分阶段实施计划

每个阶段都应可单独提交、单独回滚；除阶段 1 的配置必要改动外，不改源码。

阶段 1–3 已执行（CI 迁移除外），实施记录与验证结果见第 10 节。

### 阶段 0：基线与准备

- 从 `master` @ `d48e7b4` 建分支，例如 `feature/swift-6.4-upgrade`。
- 记录基线：工具链版本、当前失败命令与输出（可存为 PR 描述或验证记录）。
- 确认第 8 节仍需确认的决策项（iOS 15.0 与“macOS 13.0 经 SwiftPM 支持”已在本次文档修订中确认；CocoaPods 是否维护、发布版本与 CI 平台仍待定）。

### 阶段 1：恢复包清单与工程可构建（Swift 5 语言模式）

改动：

- 重写 `Package.swift`：tools-version 6.4、platforms、products、两个 target；暂时使用 `.swiftLanguageMode(.v5)`。
- `project.pbxproj`：`IPHONEOS_DEPLOYMENT_TARGET` 10.0 → 15.0；`SWIFT_VERSION` 3.0 → 5.0（两个 target 的 Debug / Release）。
- `Aho-Corasick.podspec`：`ios.deployment_target` → 15.0。
- 暂不修源码，保留现有警告。
- README 的三节平台/安装说明已先行新增（5.6 节）；SPM 安装说明在阶段 1、2 完成后才可用，发布前核对版本号与 tag。

验证：

- `swift build`、`swift test`（32 个用例通过）。
- `xcodebuild` Debug 与 Release 构建成功（仅有既有 4 类警告）。
- `swift package describe` 可正常输出清单。
- 构建覆盖 iOS 15.0 部署目标；`swift test` 在 macOS 宿主机以 `.macOS(.v13)` 下限通过。

完成标准：两条构建路径都能在 Swift 5 语言模式下运行现有测试，证明环境问题与语言迁移问题已分离。

### 阶段 2：启用 Swift 6 语言模式并清零警告

改动：

- 源码最小修复（5.2 节）：`TrieOptions: Sendable`、5 个公开静态选项、去掉 3 处冗余 `public`、`hash(into:)` 替换 `hashValue`。
- `Package.swift` 两个 target 改为 `.swiftLanguageMode(.v6)`；Xcode 两个 target 改为 `SWIFT_VERSION = 6.0`。

验证：

- `swift build -Xswiftc -warnings-as-errors` 通过。
- `swift test` 32/32 通过。
- `xcodebuild -configuration Debug` 与 `Release` 构建成功且无源码警告。
- `xcodebuild test` 在 iOS 27.3 模拟器上通过（命令见第 7 节）。

完成标准：Swift 6 语言模式下零警告、全部既有测试通过；公开 API 仅新增 `TrieOptions` 的具名静态选项。

### 阶段 3：工程元数据、CI 与文档

改动：

- podspec 版本、`swift_versions`、homepage / source；`Info.plist` 版本号；`CHANGELOG.md`。
- README 三节已先行新增（5.6 节）；发布前核对版本号、tag 与 Supported Platforms 是否与最终构建配置一致，不改动原有文字。
- 新增或更新 CI，覆盖 SwiftPM + Xcode 构建/测试；删除废弃的 Travis 配置。
- 如可行，加入 warnings-as-errors 与 `pod lib lint` 任务。

验证：

- CI 在目标 runner 上全绿；本机无法验证的 CocoaPods 项在 CI 或安装 CocoaPods 后验证并记录结果。

### 阶段 4（可选，建议独立 PR）：加固与并发

- 稳定排序与严格比较器，恢复 `testUshersFirstMatch` 或补充确定性测试。
- Unicode 边界计量修复与补充测试（非 BMP、组合字符、零宽字符等）。
- `State` 冻结 + `Trie` 等类型的 `Sendable` 承诺与跨 actor 测试。
- Xcode 工程格式现代化；README 示例编译测试；迁移到 Swift Testing。

## 7. 验证矩阵与命令

在仓库根目录执行（模拟器名称可按本机 `xcrun simctl list devices available` 调整）：

```bash
swift --version
swift build
swift build -Xswiftc -warnings-as-errors
swift test
swift build -c release
swift package describe

xcodebuild -project Aho-Corasick-Swift.xcodeproj -scheme Aho-Corasick-Swift \
  -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/ac-derived CODE_SIGNING_ALLOWED=NO build

xcodebuild -project Aho-Corasick-Swift.xcodeproj -scheme Aho-Corasick-Swift \
  -configuration Release -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/ac-derived CODE_SIGNING_ALLOWED=NO build

xcodebuild -project Aho-Corasick-Swift.xcodeproj -scheme Aho-Corasick-Swift \
  -configuration Debug -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.3' \
  -derivedDataPath /tmp/ac-derived CODE_SIGNING_ALLOWED=NO test
```

建议检查项：

- 测试矩阵：SwiftPM（macOS 宿主机）+ Xcode iOS Simulator；Debug + Release；至少覆盖阶段 1 的 Swift 5 模式与阶段 2 的 Swift 6 模式。
- 平台矩阵：`Package.swift` 的 `.iOS(.v15)` / `.macOS(.v13)`、Xcode 工程 15.0、podspec 15.0 与 README Supported Platforms 表一致；macOS 以 `swift test` 在宿主机通过作为支持验证。
- 零警告：SwiftPM 使用 `-warnings-as-errors`；Xcode 侧开启 `SWIFT_TREAT_WARNINGS_AS_ERRORS=YES` 检查一次。
- 公开 API 对照：升级前后生成公开接口（如 symbol graph），确认只新增 `TrieOptions` 的 5 个静态常量及 `Sendable` 遵循；不出现删除或改名。
- 行为：32 个既有测试全通过；若保留 `removeOverlaps` 等随机顺序实现，不要新增依赖 Set 顺序的断言。
- 性能（可选）：对长文本、大词表做一次升级前后耗时/内存对比，确认无回退。
- 分发：`pod lib lint` 需在安装 CocoaPods 的环境执行（本机不可用）。
- README 不变性：与基线比较 diff，确认只允许新增行，不删除或改写原有内容。

环境备注：本机沙箱下 `xcodebuild` 曾尝试在工作区生成 `Build/` 及写入用户级 DerivedData；验证时建议像上面一样用 `-derivedDataPath` 指向 `/tmp`，避免污染仓库与权限问题（探测产生的目录已清理）。

## 8. 风险、决策点与缓解

### 8.1 风险与缓解

| 风险 | 影响 | 缓解 |
| --- | --- | --- |
| 最低 iOS 从 10.0（pod 为 8.0）提升到 15.0（已确认） | 旧系统用户无法使用；属破坏性平台变更 | 主版本升级、CHANGELOG/README 明确说明；如必须支持旧系统，需继续使用旧 Xcode 构建，与本机最新工具链目标冲突 |
| 最低工具链提升到 Swift 6.4 / Xcode 27.3（tools-version 6.4） | 旧 Xcode 无法解析清单或编译 Swift 6 模式 | 明确发布说明；如外部消费者需要旧工具链，另评估较低 tools-version + 条件化语言模式，或维护 LTS 分支 |
| Unicode / ICU 行为差异（大小写、去音调、词边界） | 极端字符的匹配结果可能变化 | 既有 32 个测试在 Swift 6.4.4 全通过；发布前对特殊字符做差分测试，不把语义修复混入编译升级 |
| `hash(into:)` 改变 Set 遍历顺序 | 依赖同位置结果顺序的调用方可能观察到变化 | 文档声明顺序不保证；如需稳定顺序，按阶段 4 单独实现并补测试 |
| 公开 API 被意外改变（`Emit` 相等性/哈希、`State` 公开面） | 下游源码或行为兼容性风险 | 最小改动原则；`hash(into:)` 仅组合 `start`/`end`；`State` 收窄另行评审 |
| Xcode 工程被整体升级产生巨大 diff | 难以审阅、可能引入无关设置变更 | 只做目标设置的最小编辑；格式升级单独提交 |
| 本机无法验证 CocoaPods 路径 | podspec 修改可能未生效或 lint 失败 | 在 CI 或安装 CocoaPods 后运行 `pod lib lint`；未验证前不宣称支持 |
| macOS 13 支持仅经 SwiftPM 覆盖 | 使用 Xcode 工程或 CocoaPods 的 macOS 用户无法集成 | README Supported Platforms 表明确集成方式；如需 Xcode/pod 的 macOS 支持，另立任务 |
| README 示例版本（3.0.0）尚无对应 tag，且 SPM 说明依赖阶段 1、2 落地 | 用户按 README 安装失败 | 阶段 1、2 完成并发布时打 `3.0.0` tag，核对 README、podspec、CHANGELOG 版本号 |
| warnings-as-errors 因未来 SDK 新警告失败 | CI 偶发红灯 | 固定 CI 的 Xcode 版本；新警告随工具链升级显式处理 |

### 8.2 需要确认的决策

1. **最低 iOS 版本（已确认）**：15.0（Xcode 27.3 强制下限）。CocoaPods 是否仍在本 fork 维护并发布（podspec 同步提升到 15.0）？
2. **工具链兼容性**：是否只支持 Swift 6.4 / Xcode 27.3，还是需要为旧工具链维护较低 tools-version？
3. **语言模式切换方式（已实施）**：直接切到 Swift 6.0（前期已在临时副本验证只有 5 处错误，实际一次通过），未采用 5.0 → 6.0 两步过渡。
4. **并发承诺**：本次是否只修编译错误、不承诺 `Trie`/`State` 的 `Sendable`（推荐），还是同期完成 `State` 冻结与 `Sendable` 重构？
5. **行为修复范围**：排序确定性与 Unicode 边界问题是否纳入同一发布（建议拆出，避免把行为变化与工具链升级混在一起）？
6. **发布版本与渠道**：版本号已采用 `3.0.0`，podspec 的 homepage/source 已指向 fork；是否发布及如何发布 CocoaPods 仍待定（本机无法运行 `pod lib lint`）。
7. **CI 平台**：GitHub Actions 托管 runner 是否已有 Xcode 27.3，或使用自托管？
8. **macOS 支持（已确认）**：经 SwiftPM 支持 macOS 13.0+，README 与规划同步说明；Xcode 工程与 podspec 维持 iOS-only。

## 9. 工作量估算

| 阶段 | 内容 | 预估 |
| --- | --- | --- |
| 阶段 0 | 基线、决策确认 | 0.25 人日 |
| 阶段 1 | Package.swift、Xcode 设置、podspec 下限 | 0.25–0.5 人日 |
| 阶段 2 | 5 处源码修复 + 警告清理 + 双路径验证 | 0.25–0.5 人日 |
| 阶段 3 | CI、README、CHANGELOG、pod 验证 | 0.5–1 人日 |
| **必须项合计** | | **约 1–2 人日** |
| 阶段 4（可选） | 排序 / Unicode / Sendable 加固 | 1–2 人日 |

## 10. 实施记录（2026-12-31）

### 10.1 已落地改动

| 文件 | 实施内容 |
| --- | --- |
| `Package.swift` | 重写：`swift-tools-version: 6.4`；platforms 为 `.iOS(.v15)` / `.macOS(.v13)`；product `AhoCorasick`；`AhoCorasick` 与 `AhoCorasickTests` 两个 target 使用 Swift 6 语言模式；排除 `Info.plist`、旧 `.h` 与测试目录中的 Ruby 脚本 |
| `Aho-Corasick-Swift.xcodeproj/project.pbxproj` | 项目级 `IPHONEOS_DEPLOYMENT_TARGET` 10.0 → 15.0；4 处 `SWIFT_VERSION` 3.0 → 6.0 |
| `Source/Extensions/StringExtensions.swift` | `TrieOptions: OptionSet, Sendable`；5 个选项常量改为 `public static let`；移除 3 处冗余 `public` |
| `Source/Interval/Interval.swift` | 废弃的 `hashValue` 替换为 `hash(into:)`，只组合 `start` 与 `end` |
| `Aho-Corasick.podspec` | `version` 3.0.0；`ios.deployment_target` 15.0；`swift_versions = ['6.0']`；homepage / source 指向 fork |
| `Source/Info.plist`、`CHANGELOG.md` | 版本号 3.0.0 与 3.0.0 变更记录 |
| `README.md` | 纯新增 Requirements、Installation（SPM / CocoaPods）、Supported Platforms 三节（41 行新增，0 行删除/修改） |

### 10.2 验证结果（Swift 6.4.4 / Xcode 27.3）

| 检查项 | 结果 |
| --- | --- |
| `swift build --disable-sandbox --scratch-path /tmp/aho-corasick-spm-build -Xswiftc -warnings-as-errors`（Swift 6 模式） | 通过，无警告 |
| `swift test --disable-sandbox --scratch-path /tmp/aho-corasick-spm-build`（macOS 宿主机） | 32/32 通过 |
| `swift build ... -c release` | 通过 |
| 独立消费者包以 `.product(name: "AhoCorasick", package: "Aho-Corasick-Swift")` 依赖本仓库 | 构建并运行成功（输出 `hers,she 5`，同时验证 `TrieOptions` 公开选项可用） |
| Xcode Debug 构建（iOS Simulator SDK，`SWIFT_TREAT_WARNINGS_AS_ERRORS=YES`） | `BUILD SUCCEEDED` |
| Xcode Release 构建（同上） | `BUILD SUCCEEDED` |
| Xcode `test`（iPhone Duo，iOS 27.3 模拟器，Debug） | 32/32 通过，`TEST SUCCEEDED` |
| `swift package describe` | 清单可解析，product / targets 正确 |
| `ruby -c Aho-Corasick.podspec` | `Syntax OK` |
| `pod lib lint` | 未执行：本机未安装 CocoaPods，需在安装 pod 的环境或 CI 中补验 |

### 10.3 与规划的差异及待办

- 语言模式：直接切到 Swift 6.0，未执行“先 5.0 再 6.0”的两步过渡；因前期已在临时副本确认只有 5 个静态属性错误，实际一次通过。
- CI 迁移未执行：GitHub 托管 runner 是否提供 Xcode 27.3 仍待确认（第 8.2 节第 7 项）；`.travis.yml`（Xcode 10）尚在，待 CI 平台确定后替换。
- 验证环境限制：工作区沙箱曾阻止 SwiftPM 写 `.build`、运行 `sandbox-exec` 以及为 `xcodebuild test` 分配伪终端（`Pseudo Terminal Setup Error`），因此 SwiftPM 使用 `/tmp` scratch path + `--disable-sandbox`，Xcode 测试在放宽沙箱后通过；这是本次执行环境的问题，不是仓库配置，普通 CI/本地环境应直接使用第 7 节命令。
- 未创建 git commit、未打 `3.0.0` tag、未推送、未发布 pod；README 中的 `from: "3.0.0"` 与 `~> 3.0` 需在打 tag 并发布后生效。
- 第 2.2 节列出的可选加固（排序确定性、Unicode 边界、`State` 冻结与 `Sendable` 重构、CI、Xcode 工程格式升级）未在本次执行。

## 附录 A：探测命令与关键输出（节选）

```text
swift --version
  Apple Swift version 6.4.4 (swiftlang-6.4.4.3.6 clang-2100.5.3.3)
  Target: arm64-apple-macosx27.2.0
xcodebuild -version
  Xcode 27.3 / Build version 27C47

# 仓库内 SwiftPM（失败）
error: 'aho-corasick-swift': package 'package.swift' is using Swift tools version 3.1.0
       which is no longer supported; consider using '// swift-tools-version: 6.4'

# 临时副本：Swift 6 模式（首次失败）
Source/Extensions/StringExtensions.swift:10:16: error: static property 'removeOverlaps' is not
  concurrency-safe because non-'Sendable' type 'TrieOptions' may have shared mutable state
  ...（onlyDelimited / caseInsensitive / diacriticInsensitive / stopOnHit 同样报错）

# 临时副本：应用最小修复后
swift build -Xswiftc -warnings-as-errors  => Build complete!
swift test                              => Executed 32 tests, with 0 failures

# 临时副本：未改动的 Xcode 工程
error: The iOS Simulator deployment target 'IPHONEOS_DEPLOYMENT_TARGET' is set to 10.0,
       but the range of supported deployment target versions is 15.0 to 27.3.x
error: SWIFT_VERSION '3.0' is unsupported, supported versions are: 4.0, 4.2, 5.0, 6.0.
```

## 附录 B：相关文件索引

- 清单与分发：`Package.swift`、`Aho-Corasick.podspec`、`Aho-Corasick-Swift.xcodeproj/project.pbxproj`、`.travis.yml`、`Source/Info.plist`、`CHANGELOG.md`、`README.md`
- 源码：`Source/Trie/*`、`Source/Interval/*`、`Source/Extensions/*`
- 测试：`Tests/AhoCorasickTests.swift`（32 个用例）
- 本规划：`docs/swift-6.4-upgrade-plan.md`
