# CheryClone

iOS 16.3+ 原生 App。UI 按 `cherycar-173.ipa`（瑞云智行）复刻，通信层按官方 `奇瑞汽车 3.8.7` 的协议实现。

---

## 一、用 GitHub Actions 打包（没有 Mac 就用这个）

流水线在 `.github/workflows/build-ipa.yml`，跑在 `macos-15` 上，产出**未签名 ipa**，TrollStore 直接装。

```bash
# 1. 在 GitHub 上新建一个空仓库（不要勾 README / .gitignore）

# 2. 本地已初始化好 git 并完成首次提交，只需加远端
cd CheryClone
git remote add origin https://github.com/<你的用户名>/<仓库名>.git
git push -u origin main
```

push 之后去仓库的 **Actions → Build iOS IPA** 看运行结果，完成后在页面底部下载 `CheryClone-ipa` 产物，解压得到 `CheryClone.ipa`。

**手动触发 + 改包名**：Actions → Build iOS IPA → Run workflow，可填 `bundle_id`。

流水线做四件事，不只是编译：

| 步骤 | 作用 |
|---|---|
| `Guard against iOS 17+ symbols` | 用 `nm -m` 扫产物。**按 back-deploy 性质分两类判**，见下方说明 |
| `Verify bundle` | 断言 `MinimumOSVersion == 16.3`，打印 `lipo -info` 与签名状态 |
| `Package IPA` | `Payload/` + `zip`，输出 SHA256 |
| `release` job | 打 `v*` tag 时自动把 ipa 挂到 Release |

**符号守卫为什么这么写（这是本工程最有价值的一条经验）**

两类符号必须分开判，一刀切会误杀自己的合法产物：

| 符号 | 来源 | 判据 |
|---|---|---|
| `onChange(of:initial:_:)`、`Gesture.onChanged` | SwiftUI，iOS 17 引入 | **强引用即失败**。旧系统无实现、无 back-deploy，dyld 启动绑定失败直接崩——cherycar-173 就是死在这三个 `__got` 槽 |
| `swift_stdlib_strtod_clocale` | libswiftCore，Swift 5.9 引入 | **只告警**。Apple 在 libswiftCore 内置 `$ld$previous$` 重定向做 back-deploy，旧系统会映射到等价实现。这也是大量用 Xcode 15+ 编译、部署 iOS 15 的 App 能在 iOS 15 上照跑的原因 |

首次构建时守卫把 stdlib 符号也当成致命项拦了一次，实际产物里 SwiftUI 那两个符号**根本没出现**（代码写对了），只剩 stdlib 一个。按上述拆分后通过。

**实测构建结果**（2026-12-05，run #7，commit `c618999`）

```
编译        xcodebuild 成功，无 error
产物体积    1,094,123 B（1.04 MB）
产物名      CheryClone.ipa
SHA256      e22e111e62ceb0119a180e950f098b4fd52778521c565c2f11bb16c803aed78b
符号检查    无 SwiftUI iOS17 强引用；stdlib 一个弱项按 back-deploy 放行
```

**额度警告**：macOS runner 计费是 Linux 的 10 倍。公开仓库免费不限；私有仓库走免费额度只有约 **200 分钟/月**（2000 分钟 ÷ 10）。本项目单次构建约 3–5 分钟，私有仓库一个月能跑几十次，够用但别狂刷。

---

## 二、本地 Mac 编译（可选）

```bash
# 1. Mac 上打开
open CheryClone.xcodeproj

# 2. 改两处再编译
#    Signing & Capabilities → Team: 选你的开发者账号
#    Bundle Identifier: 改成你自己的（默认 com.cheryclone.app）

# 3. 命令行编译
xcodebuild -project CheryClone.xcodeproj -scheme CheryClone \
  -sdk iphoneos -configuration Release -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  IPHONEOS_DEPLOYMENT_TARGET=16.3 build

# 4. 打包成 ipa 给 TrollStore
mkdir -p Payload && cp -R build/Build/Products/Release-iphoneos/CheryClone.app Payload/
zip -qry CheryClone.ipa Payload
```

Xcode 15 及以上都行。工程用 `objectVersion = 56`，不依赖新版特性。

---

## 二、目录

```
CheryClone/
├── CheryClone.xcodeproj/          project.pbxproj（25 个源文件全部登记）
└── CheryClone/
    ├── Info.plist                 权限描述、ATS、URL Scheme、导航 App 白名单
    ├── Assets.xcassets/
    ├── App/
    │   └── CheryCloneApp.swift    入口 + RootView 路由（登录 / 拦截页 / 主壳）
    ├── Core/
    │   ├── Theme.swift            色板（42 车漆 / 7 内饰 / 4 背景）、尺寸常量
    │   ├── AppSettings.swift      @Published + UserDefaults（不用 @AppStorage，见下）
    │   ├── KeychainStore.swift    会话与 PIN 存钥匙串
    │   └── AppStore.swift         全局状态机（登录 / 车况 / 车控 / PIN）
    ├── Network/
    │   ├── Models.swift           LoginCredentials / VehicleState / CarControl / Trip
    │   ├── Endpoints.swift        主机与路径常量 + AppConfig + 错误类型
    │   ├── APIClient.swift        URLSession 封装、Bearer 注入、401 归一
    │   ├── ControlCrypto.swift    RSA PKCS#1 加密车控 PIN
    │   ├── AuthService.swift      短信登录 → TSP SDK 令牌 → 车控 JWT
    │   ├── VehicleService.swift   车况 / 行程（多键名容错解析）
    │   └── ControlService.swift   指令下发 + seq 轮询
    ├── Features/
    │   ├── MainShellView.swift    自定义 TabBar（首页/车况/位置/行程/我的）
    │   ├── HomeView.swift         3D 车模 + 状态摘要 + 车控磁贴
    │   ├── CarSceneView.swift     SceneKit 程序化车体（材质与动画驱动）
    │   ├── DetailView.swift       车身四态 / 续航 / 胎压
    │   ├── LocationView.swift     地图 / 距离 / 寻车 / 四家导航
    │   ├── TripsView.swift        行程分组 + Canvas 轨迹缩略图
    │   ├── ProfileView.swift      账号 / 入口 / 退出
    │   ├── SettingsView.swift     外观 / 车模 / 车辆 / 车控 / 服务 / 关于
    │   └── LoginView.swift        手机号 + 验证码 + 倒计时
    └── Components/
        ├── PinSheet.swift         车控 PIN 面板 + 面容
        ├── ACControlCard.swift    空调温度 / 风量 / 除霜 / 座椅加热
        ├── ControlPanelView.swift 全部指令 + onMove 排序
        └── UnauthorizedGateView.swift  未授权拦截
```

---

## 三、iOS 16.3 边界（这不是风格，是存活条件）

`cherycar-173.ipa` 装到 16.3 上闪退的根因，是它的 `__got` 里有四个 iOS 17 符号被**强绑定**：

```
onChange(of:initial:_:)        iOS 17   → __DATA_CONST,__got 0x100211b30
onChange(of:initial:_:) QOMQ   iOS 17   → 0x100211b38（7 处调用）
Gesture.onChanged              iOS 17   → 0x100211e10
swift_stdlib_strtod_clocale    Swift 5.9 → 0x1002126e8
```

`__got` 是非惰性绑定，dyld 启动时全量绑定，缺一个就 `Symbol not found`。所以改 `MinimumOSVersion` 只骗过安装检查，骗不过 dyld。

本工程反向避开，已经静态验证 0 处：

| 禁用 | 替代 |
|---|---|
| `onChange(of:initial:)` | `onChange(of:perform:)`（5 处全部用它） |
| `@Observable` / Observation | `ObservableObject` + `@Published` |
| `SwiftData` | `Codable` + `UserDefaults` / 钥匙串 |
| `ContentUnavailableView` | 自写 `EmptyHint` |
| `scrollTargetBehavior` / `scrollPosition` | 普通 `ScrollView` |
| `symbolEffect` / `PhaseAnimator` / `KeyframeAnimator` | `withAnimation` + `SCNTransaction` |
| `Map(position:)` / `MapCameraPosition` | `Map(coordinateRegion:annotationItems:)` |
| `MeshGradient` / `TipKit` | 不用 |

另外 `@AppStorage` **不能**放在 `ObservableObject` 里——它只在 SwiftUI `View` 内订阅变化，放进 ObservableObject 改了不会触发 `objectWillChange`，界面不刷新。所以 `AppSettings` 用 `@Published` + `didSet` 手动落 `UserDefaults`。

---

## 四、通信层：哪些已验证，哪些要抓包

已验证（3.8.7 的 Dart AOT snapshot 提取 + 实测探活）：

| 项 | 结论 |
|---|---|
| `https://mobile-consumer-sapp.chery.cn` | **活的**，`/car-service/*` 全部返回 `401 {"message":"未认证"}`（Spring Gateway），端点真实存在 |
| `mobile-consumer.chery.cn` | **公网不解析**，DNS 失败。snapshot 里是历史遗留，照抄会踩坑 |
| `https://cloudrivechery.mychery.com:443` | 活着，但任意路径回 `{"message":"no Route matched with those values"}`（Kong 类网关），路径必须精确 |
| `https://uaa2c.chery.cn` | 与 sapp 同一 IP 39.96.126.204；OAuth 走页面 |
| `/auth/oauth/token` | `401.unauthorized`，需 Basic 客户端凭证 |

已落地的端点：`getTspSdkToken`、`getTSPInfo`、`changePassword`、`getTspVehicleInfo`、`getTSPUserinfoV2`、`treeBindPortal`、`tsp-message/*`、`ble-authorized/*`。

**要抓包补齐的（`Network/Endpoints.swift` 的 `AppConfig`）：**

```swift
oauthClientID / oauthClientSecret   // /auth/oauth/token 的 Basic 凭证
sendSmsCodePath                     // 发送短信验证码
verifySmsCodePath                   // 校验并换 accessToken / vin
vehicleStatePath                    // 车况查询
tripListPath                        // 行程列表
controlDispatchPath                 // 车控指令下发
controlResultPath                   // 结果轮询（可选，不填则按下发即成功）
```

没填的端点不会崩，会按车友版原话报 `「XX参数待抓包，暂不可用」`（`EndpointError.notConfigured`）。

抓包建议：你设备 16.3 + TrollStore 能直接装官方 3.8.7（它支持 15.0）。用 Loon/Surge 脚本或 Charles/Proxyman 中间人，抓这四条链路：启动、短信登录、首次拉车况、一次上锁。

---

## 五、必须知道的三个坑

**1. 服务端认客户端，不认协议。**
车友版的实测证据：`该手机号未获得授权，请联系管理员`、`微信扫描二维码自助授权`，且它把 UA 写死成官方 Flutter（`Dart/3.10 (dart:io)` + 官方 iOS UA）。说明奇瑞后端对第三方客户端有识别与白名单。本工程保留同样的 UA 策略，但**能不能通取决于服务端**，抓包后才知道。这是 B 路线最大的不确定项。

**2. 3D 车模是程序化替代，不是原模型。**
车友版的 Arrizo 8 模型是运行时从 Sketchfab 下载的（GARAGISTA，CC BY 4.0），**不在 ipa 里**。本工程用 `SCNBox` 拼出车体，材质（车漆/内饰/轮毂/卡钳/氛围灯）、姿态、门/窗/天窗/后备箱/引擎盖动画全部按车友版的节点语义实现。拿到真模型后，只换 `CarSceneView.buildBody()`，外部接口不变。

**3. 车窗/天窗/座椅等参数可能与真车不一致。**
车友版自己也承认一半功能 `参数待抓包`。本工程的 `CarControl.cmdName(for:)` 是占位映射，抓包后改这一处即可。

---

## 六、交付状态

| 层 | 状态 |
|---|---|
| 工程结构 / pbxproj | 完成（25 源文件全部登记，无悬空引用，括号平衡） |
| iOS 16.3 API 合规 | 完成（静态验证 0 违规，CI 产物符号检查通过） |
| UI 层（7 页 + 4 组件） | 完成，结构等价复刻 |
| 3D 场景 | 完成（程序化车体 + 全材质/动画驱动） |
| 登录 / 车况 / 行程 / 车控 / PIN 加密 | 逻辑完整，端点待注入 |
| **编译** | **已通过**（GitHub Actions macOS runner，Xcode 16） |
| 打包 | 已通过（未签名 ipa，1.04 MB） |
| 真机运行 | 待验证（TrollStore 安装后测） |
| 协议连通验证 | 端点存在性已证，凭证链待抓包 |

编译期踩过的坑，按出现顺序（都被 CI annotation 抓到，不是猜的）：

1. `Theme.swift` 色板用 tuple + `ForEach(id: \.key)` —— Swift 不支持 tuple 的 key path
2. `PaletteItem` 用位置参数但 memberwise init 是 `init(key:hex:label:)`
3. `PanelCard { }` —— memberwise init 不带 `@ViewBuilder` 标注，尾随闭包匹配不上
4. `SCNVector3` 只收 `Float`，而 `[(Double, Double)]` 与 `[-1.0, 1.0]` 都是 Double
5. `for side in [-1.0, 1.0]` 两处同名 `sides` 重复声明
6. `SCNVector3(0, 0, .pi / 2)` 的 `.pi` 推断歧义
7. **`endpoints.swift` 里 `enum Path` 遮蔽了 `SwiftUI.Path`** —— 导致 `Path()` 报 "no accessible initializers"

第 7 条最隐蔽：一个跟界面毫无关系的端点常量枚举，把整个工程的 `Path` 变成不可构造。已改名 `APIPath`。

下一步优先级：TrollStore 装包实测 → 抓包补 `AppConfig` → 跑通登录 → 再调 UI 视觉细节。
