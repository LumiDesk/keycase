# 技术取舍

只记录**当前有效**的决策与理由，不复述历史方案。

## 容器与加密

- **单文件容器 `KCV1`，不是 SQLite。** 密码库必须静态加密，SQLite 会把明文/页缓存写到
  WAL 与临时文件；单文件容器同时让原子替换、备份与跨设备导入变简单。
- **KDF 默认 Argon2id 64 MiB / 3 轮 / p=2。** 参数写在容器头里，解锁时按头里的参数计算；
  读取时校验 64 KiB–256 MiB、1–10 轮、p=1–8，超限直接拒绝，避免恶意备份拖垮内存。
- **AES-256-GCM，密文后附 16 字节 tag。** 正文是 gzip 压缩后的 JSON，`vaultId` 作为 AAD
  绑定；口令槽位用 slot id + 类型作为 AAD。payload 为 `schemaVersion 2`，条目只用互斥的
  `login` / `totp` 嵌套对象。
- **KDF 与解密在后台 isolate；正文加密在主 isolate。** `Isolate.run` 的闭包会连同所在方法
  上下文一起被发送，在写队列闭包里调用会报 unsendable；正文只有几十 KB，主 isolate 加密
  只要几毫秒。
- **改主密码：生成新的 vault key。** 新口令只包裹新 key，正文用新 key 重新加密（新 nonce）。
  这样即使旧备份与旧密码同时泄露，也无法解密改密后的数据；代价是必须撤销生物识别登记，
  由用户用新密码解锁后重新启用。

## 生物识别

- **vault key 用 Android Keystore 的 AES-256-GCM 密钥包裹后存在 SharedPreferences**，
  解锁前先过系统 BiometricPrompt。没有使用 `setUserAuthenticationRequired`：它与
  BiometricPrompt 的有效期在部分机型上互相竞争，会出现“验证通过但解密失败”。Keystore
  密钥不可导出，但**不由 BiometricPrompt 在密码学层强制用户在场**；拿到应用 UID 的执行环境
  可以绕过应用层提示。
- 换库、恢复备份后 `vaultId` 不匹配会自动清除包裹密钥，避免拿旧 key 解新库；改密后主动清除
  旧登记；删除库/关闭生物识别会删除 Keystore 别名。
- 主密码始终是兜底路径；生物识别不可用或被系统清理时退回主密码。

## 数据与备份

- **备份只有一种形态**：同一容器的副本 `.kcbak`。自动快照写用户选定的 SAF 目录（其下的
  `KeyCase/` 子目录），保留最近 10 份；只在内容型修改与 HOTP 计数递增后写，同一进程会话内
  1 分钟最多一次；轮转只处理 `keycase-*.kcbak`，按修改时间由新到旧排列并始终保留本次文件。
  快照先写不参与轮转的临时文档，完整写入后再改为正式名；主动导出通过原生
  `ACTION_CREATE_DOCUMENT` 选择目标 URI 后直接写入。
- **WebDAV 是可选的第二个备份目标，不是同步。** 用户填写已有集合 URL、账号与应用密码，应用
  只操作其下 `KeyCase/`。手动和自动上传都是同一 `.kcbak` 容器字节；不写临时文件，下载也有界
  留在内存。自动上传仅在应用运行且解锁时执行：保存后把密文字节与 revision 交给单 worker
  协调器，latest-wins 合并，不阻塞 `_opTail` 或本地保存结果。只有远端 `PROPFIND` 核验大小（若
  服务器提供）通过才算成功，pending 只在上传版本仍是最新 revision 时清除；认证/策略等
  不可重试错误暂停自动上传，等待重新配置或手动上传解除。
- **WebDAV 连接测试先建目录、PROPFIND、写探针、再删探针。** 自动备份名带当前库/安装的 8 位
  随机 scope 与 UTC 时间，手动名不带 scope；自动轮转只处理同 scope 的自动备份并保留最近 10
  份，手动上传永不自动删除。`PUT` 带 `If-None-Match: *`，不覆盖同名文件；轮转 404 视为已删，
  其它失败只显示警告，不回滚已成功上传。
- **WebDAV 协议客户端用 `dart:io HttpClient` + `xml`。** 不引入独立 WebDAV SDK：需要自己
  控制不跟随重定向、有界读取、取消、超时、Basic 头与只依赖严格文件名的同源 URL。`PROPFIND`
  响应上限 4 MiB / 1,000 项，下载上限复用 `VaultContainer.maxContainerBytes`；`PROPFIND`
  href 不作为请求目标，避免跨源/跨目录删除。
- **WebDAV 凭据用独立 Keystore 别名 AES-256-GCM 加密。** URL、账号、应用密码与私网 HTTP
  确认组成不透明载荷，存独立 SharedPreferences 的 IV/密文；别名与生物识别 vault key 分开，
  改主密码或恢复备份不会误删。偏好只存非秘密状态（configured/auto/pending/scope/时间/错误
  码）。解锁后才载入内存，锁定、断开或删除保险库时清空/清除；保存失败回滚旧密文。拥有
  应用 UID 或 root 的执行环境仍可滥用该别名，和现有 Keystore 威胁边界一致。
- **网络传输默认 HTTPS；HTTP 只允许本机/私网且必须确认。** 不绕过证书校验；公网 HTTP 拒绝。
  允许的 HTTP 主机限于 localhost、`.localhost`/`.local`/`.home.arpa`、回环/RFC1918/链路
  本地/CGNAT `100.64.0.0/10` 的字面 IP、IPv6 `::1`/`fc00::/7`/`fe80::/10` 及 IPv4-mapped
  私网地址。因为 Android network security config 不能按动态私网范围设白名单，Manifest 以
  system trust + cleartext 允许，由 `WebDavEndpoint` 唯一策略入口和确认流程约束；不跟随
  任何重定向。确认绑定 URL，地址改变后必须重新确认。私网 HTTP 明文经过局域网的风险由用户
  在警告中确认，UI 优先推荐 HTTPS。
- **版本策略**：容器 `formatVersion` 保持 1，payload 当前 `schemaVersion 2`；升级前先读
  `schemaVersion`，比当前新的库提示升级应用，与当前 `schemaVersion` 不一致的库/备份拒绝读取。
  未来只追加迁移段，不回改历史段。
- **容器读写有统一上限**：头部 1 MiB、正文 64 MiB，gzip 解压有输出上限；封包、保存与
  SAF 导入都使用同一个整文件上限。导入走原生流式读取，在分配前检查声明大小并在读取中
  计数，不把所选文件复制到应用缓存。Aegis 导入对 scrypt 参数设上限，避免恶意文件把内存打满。

## 工具链与依赖

- **依赖锁文件以固定 Flutter 3.47.2 的解析结果为准。** `pubspec.lock` 必须能通过
  `flutter pub get --enforce-lockfile`，且不得被该命令改写。Dependabot 生成的 pub 分组 PR
  可能带有不符合 Flutter SDK 传递依赖约束的锁文件（例如 `flutter_test` 固定的 `test_api`）；
  合并前必须用固定 Flutter 版本验证，不一致时由该版本 `flutter pub get` 重新生成并提交，
  不手改锁文件。CI 的普通 `flutter pub get` 会静默重算锁文件，因此绿色 CI 本身不证明
  锁文件与工具链一致。

## UI 与技术选型

- **状态管理用 `ChangeNotifier` + `InheritedNotifier`**，不引入 Provider / Riverpod / Bloc。
- **保险库写入串行化。** Controller 用一个操作队列串行所有写操作；Repository 用会话 epoch
  阻止锁定/换库后仍在途的保存复活会话。解锁、恢复与改密在提交时递增 epoch；磁盘临时文件
  写完后的最后复核与 rename 处于同一无 await 临界区。
- **安全默认值**：截图保护默认开；复制密码/验证码后 60 秒自动清除剪贴板（内容仍匹配才清）；
  自动锁定默认立即。
- **锁定用全屏解锁路由覆盖当前页面，不销毁导航栈。** 解锁后回到锁定前的页面和 Tab；
  vault key 与保险库数据仍立即清空，页面里未保存的编辑草稿作为界面状态留在锁屏下方；
  解锁后重新隐藏此前揭开的密码/验证码。所有异步页面收尾只处理自己的路由，不能弹掉锁屏。
- **锚点菜单用外部库 `anchored_menu`**，应用只把设计令牌桥接到 `AnchoredMenuThemeData`；
  不维护本地菜单实现。
- **弹窗用 `lumidesk_flutter_ui` 的 `solid_dialog` 包，不维护 Material Dialog 壳。** 主题
  通过 `SolidDialogThemeData` 桥接 KeyCase 令牌；确认/说明/文本输入由 `pages/sheets.dart`
  的薄封装统一，输入保留原始文本（密码不 trim）并支持隐藏字符与多行。底部弹层只用于动态
  选择/调参面板，不承载文本输入。破坏性按钮由确认封装局部设定可读前景色，避免亮主色的
  `onPrimary` 与 danger 填充背景对比度不足。
- **界面跟随系统字体，验证码使用精简等宽子集。** 界面不指定字体家族，由 Android 系统
  提供拉丁字母与中文回退，不随 APK 打包整套中文字库。验证码固定使用 `kcCodeFontFamily`：
  JetBrains Mono v2.304 的官方 Regular / Bold 静态字体经 `pyftsubset` 裁剪，仅保留空格、
  `0-9` 与 `A-Z`（U+0020、U+0030–U+0039、U+0041–U+005A，共 37 个码位），覆盖 TOTP/HOTP
  数字与 Steam 大写字母。两份字体合计约 37 KB，许可证为 SIL OFL 1.1，随资源登记进开源
  许可页。等宽保证数字与 Steam 字母都占相同的 0.600em 字符步进；
  `FontFeature.tabularFigures` 不能约束比例字体里的字母，因此不能替代等宽字体。
  隐藏态不渲染字体圆点字符，而是按同一验证码样式的字符中心绘制几何圆；这样圆的大小、
  位置和胶囊宽度不依赖具体字体字形。
- **开关选中态固定使用白色圆点。** 主色在深色主题下经对比度校正后可能需要黑色前景，
  该前景只用于文字和图标；开关轨道若过亮，单独压暗轨道直到与白色圆点达到 3:1，
  从而不改动全局主色与 `onPrimary` 的正文对比度策略。
- **图标包随 APK 打包，三套共 6810 个 SVG 文件（约 16 MB 十进制）。** 目录声明不递归，因此
  `pubspec.yaml` 要分别列出每套包的目录、`SVG/` 子目录与许可证文件。
  - `simple`：KornaVue/aegis-simple-icons v269（Simple Icons，CC0），圆形品牌色徽章。
  - `dashboard`：homarr-labs/dashboard-icons（Apache-2.0），全彩服务 logo。只收每个品牌的
    主文件（去掉 `-dark`/`-light`/`-wordmark` 等变体），跳过 >25 KB 的巨型 SVG 与
    `<text>`/`<image>`/`<symbol>`/`<foreignObject>` 文件，并把 CSS 类规则摊平成元素属性
    ——`vector_graphics_compiler` 不解析样式表，不摊平会整片变黑。
  - `aegis`：aegis-icons（CC0），单色 2FA 徽章；只收与上面两套不重名的图标，
    避免选择器里出现两个同名徽章。
  - 自动匹配按 `simple → dashboard → aegis` 的包顺序合并三套 issuer 表，先到先得；
    图库按稳定 ref 去重索引（当前 6803 个唯一入口，重复名称不产生重复 key）。
  - 全彩包里大量纯黑字形在深色卡片上不可见，渲染时统一垫 `kcIconPlate` 浅色底板。
- **品牌图标直接渲染 SVG**，不转成字体或位图：`flutter_svg` 按 SVG 文本缓存解析结果，
  列表滚动不会重复解析。应用自己的原始 SVG 文本缓存有容量上限，并在加载时绕过
  `rootBundle` 的永久字符串缓存。
- **换码动效自己实现，不引第三方动效库。** `KcAnimatedCode` 用一个 `AnimationController`
  做进出两层：飘散把旧码按 `TextPainter` 量到的字形位置拆成逐字粒子（上飘、缩小、淡出），
  滚动让旧码上移淡出、新码从下方推入。系统「移除动画」或用户关闭时降级成直接替换，
  列表里也不会因此多出常驻 ticker。
- **触感统一走 `KcHaptics` 与 Flutter `HapticFeedback`，不引入振动插件。** 只使用系统提供的
  `selectionClick` / `lightImpact` / `mediumImpact` 三档，交给 Android 默认触感实现适配设备差异；
  每次触发都读取设备偏好，关闭时完全跳过平台通道，缺少马达或平台调用失败时静默降级。
- **不引入图表库**：本应用没有统计图表需求。

## 网络与限制

- 网络行为只有用户点击「检查更新」请求 GitHub Release，以及用户配置/开启的 WebDAV
  测试、上传、列备份和下载；自动上传仅在应用运行且解锁时由保存/解锁/回前台触发，没有
  后台定时任务或轮询。没有账号、统计上传或 LumiDesk 云服务。
- 自动快照需要用户先选一个 SAF 目录；没有目录时不会写任何文件。
- WebDAV 自动上传需配置并开启；断开只停止本机自动上传并清除本机凭据，不删除远端文件。
  修改主密码后旧远端备份仍由旧主密码解密，应用不自动删除它们。
- Release APK 只构建 `arm64`，体积约 40 MB。
- 主密码无法恢复；改密码或换设备前先导出加密备份。
