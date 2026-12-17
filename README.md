# 佳游 · Flutter 离线游戏大厅

当前版本 `v1.0.1+2`（iOS 版本 `1.0.1`，构建号 `2`），交付文件名 `LjyAppGame.ipa`。包含离线大厅和《我会整理》，不包含账号、联网或支付。

## 工程结构

- `lib/main.dart`：启动入口；`lib/app/`：宿主装配、路由、大厅、会话调度和平台存档。
- `packages/game_core`：模块、清单、会话、取消和存档契约；`packages/game_ui`：共用 UI。
- `packages/game_tidy`：《我会整理》。儿童房默认开放，标准档每局随机打散 6–8 件物品，进阶档为 9–11 件；两档均抽取一个可选的分类任务。首次结算得 1 星，首次完成该局任务再得 1 星；同一局不会重复发奖。花费 3 星解锁厨房，体验餐具、水果和锅具分类；花费 5 星可独立解锁书房，体验文具、图书和文件分类，无需先解锁厨房。书房包含文具架、书架和文件盒，以及 12 种可抽取物品。任一房间的标准档结算时放对至少四分之三的物品，即可解锁进阶档，不消耗星星，不要求完成小任务。只在本机保存星星余额、厨房、书房和进阶档的解锁状态，不保存单局摆放或任务进度。家具中的示范物品不参与评分。

依赖方向：`宿主 → 模块与基础层`；`模块 → 基础层`；模块之间不互相导入。启动只读静态清单；游戏进入 `/play/:gameId` 后才创建会话。游戏与宿主共享进程，不是安全沙箱。iOS 端游戏代码随 App 静态发布，懒初始化不代表按需下载。

### 接入模块

1. 在 `packages/` 下创建 `game_<id>` Flutter package，依赖 `game_core`，需要共用 UI 时依赖 `game_ui`；在模块自己的 pubspec 声明素材。
2. 实现 `GameModule`、`GameManifest` 和每次新建的 `GameSession`，只从公开入口导出模块工厂。会话默认暂停，响应加载取消，并通过 `GameContext.store` 写入带 `schemaVersion` 的存档。
3. 根 pubspec 添加 path 依赖，在 `lib/app/bootstrap.dart` 注册模块。通用 `/play/:gameId` 会自动接入，不为每个游戏新增全局路由。
4. 验证窄窗口、进入和退出、存档隔离、前后台切换，记录新增模块前后的同环境 Release 包体。

### 游戏模块通用流程

- 从大厅启动游戏，加载成功后先进入模块主菜单；主菜单提供开始游戏和「返回大厅」，后者调用 `GameContext.requestExit`。仅在会话的 `needsExitConfirmation` 为 `true` 时，宿主会先确认，再关闭会话并返回大厅。
- 游玩界面由模块呈现；齿轮打开暂停菜单，提供「继续游戏」「重新开始」「主菜单」。结算页提供「再来一局」和「主菜单」，不直接返回大厅。
- 模块加载完成后，主菜单、游玩和结算均不显示宿主标题栏，系统返回也不会退出到大厅。加载、失败等宿主状态页仍提供返回入口。
- 《我会整理》仅在主菜单显示余额并提供厨房、书房的星星解锁。余额达到价格时可点击锁定卡片，二次确认后扣星并永久解锁，不自动开局；结算不提供花费星星的操作。进阶档仍在标准档正确归类至少 75% 后解锁，不消耗星星。

### 游戏模块全屏规范

所有新接入的游戏和新增场景都要按全屏布局开发和验收。全屏是指铺满宿主提供的当前窗口，不等于强制横屏或退出 iPad 多任务。

- **场景铺满，控件避让。** 宿主在模块加载成功后不显示标题栏，也不对整个模块套 `SafeArea`；模块背景和游玩场景铺到窗口边缘。菜单、结算内容，以及暂停、提交等必要操作控件由模块按需使用 `SafeArea`，避开刘海、圆角和底部手势区。宿主的加载、失败页仍保留安全区和返回入口。
- **按当前窗口适配。** 不以固定设计尺寸撑开窗口，也不因等比缩放留下非设计性的边带。背景可按需要裁切或重排；道具、图标和文字保持比例，关键交互区域不能被裁掉。场景缩放或重新布局后，拖拽位置和命中区域须与画面一致。
- **接入时验收。** 检查 iPhone 横屏、iPad 横竖屏和窄窗口：场景四边铺满，控件可见可点，拖放命中正常，退出游戏后大厅恢复原有布局和系统界面。

## 本地检查

```sh
flutter pub get
flutter analyze
flutter test
```

模块可在各自的 package 目录单独执行 `flutter pub get` 和 `flutter test`。

## iOS 构建与导出

### 统一构建配置

- 本地：在仓库根目录自行创建 `config.local.json`，该文件已被 Git 忽略。当前没有配置字段，内容为 `{}`；新增字段统一使用 JSON 对象中的字符串值。需要配置时运行 `flutter run --dart-define-from-file=config.local.json`，本地构建同样传入该参数。
- CI：在 GitHub 仓库 **Settings → Secrets and variables → Actions → Repository secrets** 新建 `IOS_BUILD_CONFIG_JSON`，值为完整 JSON（当前填 `{}`）。以后每次增删字段，都同步更新本地 JSON 和这个 Secret。工作流缺少 Secret 或格式不合法时会停止构建；临时 JSON 不随 IPA 上传。
- 架构：`本地 JSON / Actions Secret → dart-define → 宿主装配 → 模块所需的接口`。新增字段时由宿主使用 `const String.fromEnvironment('字段名')` 集中读取，有必填字段时同步增加 CI 校验。游戏包不直接读取构建配置。版本号、应用名等构建元数据仍由 `pubspec.yaml` 和 iOS 工程管理。
- 安全边界：Actions Secret 保护的是 CI 输入，不会让编译进客户端的值保密。接口地址和公开配置可注入；服务端令牌、签名私钥等机密不要放进这份 JSON。

### GitHub Actions：无签名 IPA

沿用 `Ljy.App.Tool` 的方式：将工程和 workflow 提交并推送、设置 `IOS_BUILD_CONFIG_JSON` 后，在 GitHub Actions 选择 **Build unsigned iOS IPA → Run workflow**，或推送与应用版本一致的标签 `v1.0.1+2`。工作流不需要 Apple 签名凭证。

工作流运行 Flutter 检查、编译 iOS 模拟器版本，再用 Xcode 编译无签名 Release 设备版。成功后从该次运行的 **Artifacts → LjyAppGame-unsigned-ipa** 下载并解压，得到 `LjyAppGame.ipa`。运行摘要记录包体字节数及最大压缩条目，dSYM 如有生成则单独上传。

**无签名 IPA 不能直接安装到普通 iOS 真机，也不能上传 TestFlight 或 App Store。** 模拟器编译通过也不等于横竖屏及窄窗口交互已验收。

### 签名分发

使用安装了 Flutter 和 Xcode 的 macOS 环境。签名使用自己团队下的独立 Bundle ID、证书和描述文件；仓库默认 Bundle ID 仅用于本地工程，按实际签名配置 Runner。凭证不要提交到仓库。

```sh
flutter pub get
flutter build ios --simulator
flutter build ipa --release --build-name=1.0.1 --build-number=2
```

使用 Xcode 或 `--export-options-plist` 选择与分发渠道、签名匹配的导出配置。导出后将 `build/ios/ipa/` 中的 IPA 文件命名为 `LjyAppGame.ipa`，不修改包内内容。通过 TestFlight 或 App Store 正常分发；如需 Ad Hoc，使用对应描述文件与设备名单。不要为离线模块添加无关权限或后台模式。

## 设备验收与基线

iPhone 进入任一游戏时请求横屏沉浸，返回大厅时恢复竖屏和系统界面；iPad 不锁方向、不退出多任务，按当前窗口大小布局。

当前交付不将 Windows 上的 Dart/Flutter 检查视为 iOS 验收。待在 macOS 模拟器和 iOS 真机分别记录：设备/系统、iPad 横竖屏和窄窗口、iPhone 横竖屏、后台暂停和恢复、退出手势与回大厅、连续进出内存趋势。真机 Profile/Release 另测冷启动、大厅到游戏首帧及游戏帧耗时。记录 Release IPA 字节数和最大压缩条目，保留符号文件在 IPA 之外。尚未建立 iOS 包体及性能基线。
