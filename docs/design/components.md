# 组件与纯函数注册表

新增 Widget / 弹层 / 纯函数前先查这里；命中就复用或参数化扩展，禁止为同一
交互再写一套同构组件。新增、改名或删除可复用件时同步本文件，并在测试中覆盖
它的关键路径。

## 0. 选择规则

| 需求 | 唯一入口 |
|---|---|---|
| 2–8 项静态受控单选（设置、排序、令牌参数等） | `KcMenuRow<T>`（基于 `anchored_menu`） |
| 页面头部的「更多」动作 | `AnchoredMenuButton` / `AnchoredMenuAnchor` |
| 单行/多行文本输入 | `showKcTextInput` |
| 危险或不可撤销操作确认 | `showKcConfirm` |
| 搜索、网格、滑条等自定义面板 | `showKcSheet` |
| 页面内复杂表单（如修改主密码） | `showSolidDialog` + `SolidDialog` 或整页，不套单选弹层 |
| 复制到剪贴板 | `copyToClipboard` |
| 触感反馈 | `KcHaptics.selection` / `.light` / `.medium`（`lib/app/haptics.dart`） |
| 备注等长文本展示 | `KcTextSection` |

- **单选没有底部弹层入口**：2–8 项静态选项必须走 `KcMenuRow<T>` /
  `AnchoredMenuChoice<T>`，不要新增第二套单选控件。
- **禁止裸写 `showModalBottomSheet`**：只在 `lib/pages/sheets.dart` 内实现统一
  圆角、拖拽把手、安全区与最大宽度。
- **禁止自造同构组件**：需要变体时先给现有组件加参数；只有交互本质不同才新增，
  并同步本文件与测试。
- **Dialog 统一用 `solid_dialog`**：通用确认、说明、输入走本节 helper；页面专用表单用
  `showSolidDialog` + `SolidDialog`。不得直接使用 Material `AlertDialog` / `showDialog`。
- **不要用分段控件承载表单单选**：分段控件不属于本项目的组件集。
- **设置页分两级**：`SettingsPage` 是一级分类入口，二级页在
  `lib/pages/settings_sections.dart`，统一使用 `KcSubHeader`；行内交互继续复用
  `KcSettingsRow`、`KcSwitchRow` 与 `KcMenuRow<T>`，不另造设置控件。
- **触感统一入口**：所有触感经 `KcHaptics` 触发，每次读取 `hapticFeedback` 偏好；设备不支持或
  平台调用失败时静默降级。`KcSettingsRow`、`KcSwitchRow`、`KcMenuRow`、`KcCard`、`KcDetailRow`、
  `KcSubHeader`、`KcSpeedDial`、条目行与图标网格格子已在交互处内置触感，调用方不要重复触发；
  页面自定义交互直接调用三档方法，禁止直接使用 Flutter 的 `HapticFeedback`。

## 1. 页面骨架（`lib/app/common_widgets_scaffold.dart`）

| 组件 | 用途 |
|---|---|
| `KcPage` | 页面容器：背景色、左右 2dp 补偿、最大宽度 440dp |
| `KcCard` | 内容卡片：16 圆角、细描边、默认内边距 14×12、可选 `onTap` |
| `KcHeader` | 根页面头：标题 + 副标题 + 右侧动作，固定 56dp |
| `KcSubHeader` | 二级页头：返回按钮 + 标题 + 动作 |
| `KcSettingsSubpage` | 设置二级页骨架：`KcSubHeader` + 可滚动设置内容（统一 Scaffold/SafeArea/KcPage） |
| `KcSectionLabel` | 卡片外的分组标签 |
| `KcEmptyState` | 空态：圆形图标 + 标题 + 说明 + 可选主操作 |

## 2. 展示（`lib/app/common_widgets_display.dart`）

| 组件 | 用途 |
|---|---|
| `LetterAvatar` | 首字母头像，颜色按内容哈希稳定 |
| `KcItemIcon` | 条目图标：品牌图标优先，回落到头像 |
| `KcCodeCapsule` | 固定宽度验证码胶囊（JetBrains Mono 子集；可隐藏，点击由令牌行决定揭开/复制） |
| `KcAnimatedCode` | 会做换码过渡的验证码文本；`KcCodeEffect` 决定飘散/滚动/淡入/直替 |
| `KcHiddenOtpCode` | 按等宽验证码排版生成统一尺寸的圆形占位，只绘制几何图形，不渲染数字文本 |
| `KcCountdownRing` | 倒计时环，最后 5 秒转警示色 |
| `KcDetailRow` | 详情行：标签 + 值 + 复制/尾随操作；左右留白 14、最小高度 48（值最多两行，长文本改用 `KcTextSection`） |
| `KcTextSection` | 分组标题 + 卡片内长文本（备注）：高度自适应、可长按选择、无复制按钮 |
| `KcInlineError` | 表单/页面内联错误（图标 + 文本 + 语义色） |

## 3. 表单与动作（`lib/app/common_widgets_forms.dart`、`common_widgets_navigation.dart`）

| 组件 | 用途 |
|---|---|
| `KcSettingsRow` | 设置行：图标 + 标题/副标题 + 尾随控件或 chevron |
| `KcSwitchRow` | 开关行（整行可点；`onChanged` 为 null 时禁用） |
| `KcRowDivider` | 卡片内分隔线（左右留白 14，穿过图标下方） |
| `KcMenuRow<T>` | 静态单选行：设置页样式或 `dense` 紧凑样式，内部统一锚点菜单 |
| `KcLabeledField` | 带外置标签的输入框；密码框自动关闭建议/纠错；多行备注传 `minLines` + `maxLines: null` 自动增高 |
| `KcValueRow` | 卡片内「标签 + 当前值 + chevron」，用于需要自定义弹层的字段 |
| `KcPasswordStrengthBar` | 主密码强度条（`lib/app/password_strength.dart`） |
| `KcSpeedDial` / `KcSpeedDialAction` | 主 FAB + 向上展开的动作组：动作错位缩放淡入、加号旋转 45° 成叉；每个动作有独立 heroTag |

`KcMenuRow<T>` 的 `keyPrefix` 用于锚点菜单项的稳定 key，页面传入
`settings_language`、`editor_token_type` 这类前缀；不要在页面里自己拼
`AnchoredMenuItem` 列表。

## 4. 弹层（`lib/pages/sheets.dart`）

| 入口 | 用途 |
|---|---|
| `showKcSheet<T>` | 仅用于动态选择/调参内容的统一底部弹层（圆角、拖拽把手、安全区、最大宽度） |
| `showKcConfirm` | 基于 `SolidDialog` 的二次确认；`destructive: true` 用于危险操作 |
| `showKcTextInput` | 基于 `SolidDialog` 的单行/多行文本输入；支持隐藏字符，返回原始文本，取消返回 `null` |
| `showKcInfo` | 基于 `SolidDialog` 的信息框（隐私/说明），传入应用本地化关闭文案 |
| `runWithKcLoadingDialog<T>` | 不可取消的阻塞加载框，按路由身份关闭，返回任务结果 |
| `runWithKcProgressDialog<T>` | 可取消的阻塞进度框；取消只调用 `onCancel`，任务收尾后按路由身份关闭 |
| `copyToClipboard` | 复制 + 轻反馈与轻击触感；默认 60 秒后清除仍匹配的内容 |

排序、设置项、令牌参数等 2–8 项静态单选直接使用 `KcMenuRow<T>`；视觉令牌在
`buildKeyCaseTheme()` 里通过 `AnchoredMenuThemeData` 桥接，页面不覆写颜色与圆角。
`showKcSheet` 只用于动态选择/调参内容（图标搜索画廊、取色器、远端备份等动态列表），
不能拿它承载简单的选项列表。`solid_dialog` 的主题通过 `SolidDialogThemeData` 由
`buildKeyCaseTheme` 桥接；破坏性按钮的前景由 `showKcConfirm` 局部校正，保证对比度。

## 5. 领域组件

| 组件 | 位置 | 用途 |
|---|---|---|
| `KcLoginTile` | `lib/pages/item_tiles.dart` | 登录项行 |
| `KcTokenTile` | `lib/pages/item_tiles.dart` | 令牌行（验证码 + 倒计时；揭开/复制/点外部隐藏） |
| `KcLetterHeader` | `lib/pages/item_tiles.dart` | 字母分组头 |
| `KcBrandIcon` | `lib/app/icons/brand_icon.dart` | 品牌 SVG 渲染；全彩包自动垫浅色底板 |
| `KcIconGrid` | `lib/app/common_widgets_display.dart` | 图标网格：图标 + 名称 + 风格标签；选择器与图标库共用，`keyPrefix` 决定格子 key |
| `KcFeedbackHost` | `lib/app/feedback.dart` | 根级轻反馈宿主 |

WebDAV 相关页面：`WebDavSettingsPage`（`lib/pages/webdav_settings_page.dart`）、
`WebDavRestorePage`（`webdav_restore_page.dart`，支持 `transient` 认证页临时连接）、
`showWebDavConfigDialog`（`webdav_config_dialog.dart`，测试通过才可保存，密码不回填）。

底部导航页签设置页：`NavTabsSettingsPage`（`lib/pages/nav_tabs_settings_page.dart`），
用 `ReorderableListView` 的显式拖动柄（`ReorderableDragStartListener`）排序；行内复用
`KcSettingsRow` + 行尾 `Switch`，拖动柄位于开关左侧。列表只含首页、登录项、令牌，设置页签
固定排在最后；拖动手柄和设置固定最后的说明都在页面底部小字区。

## 6. 纯函数

| 函数 | 位置 | 说明 |
|---|---|---|
| `generateOtpCode` / `otpCounterAt` / `otpSecondsRemaining` / `nextOtpCode` | `lib/app/otp/otp.dart` | RFC 6238 / 4226 / Steam |
| `formatOtpCode` / `hiddenOtpCode` | `lib/app/otp/otp.dart` | 分组与隐藏态排版；隐藏态保留分组空格 |
| `parseOtpauthUri` / `buildOtpauthUri` | `lib/app/import/otpauth_parser.dart` | 链接解析与生成 |
| `parseGoogleMigration` | `lib/app/import/google_migration.dart` | Google Authenticator 迁移链接 |
| `auditVault` / `isWeakPassword` / `masterPasswordScore` | `lib/app/security/security_audit.dart` | 安全中心与主密码强度 |
| `sortItems` / `groupByInitial` / `searchItems` | `lib/app/vault/vault_query.dart` | 列表排序/分组/搜索 |
| `normalizeUrl` / `displayUrl` | `lib/app/util/url_tools.dart` | 网址校验 |
| `generatePassword` | `lib/app/util/password_generator.dart` | 随机密码 |
| `formatDateTime` / `formatDate` / `formatRelative` | `lib/app/util/date_format.dart` | 日期与相对时间格式化，全部走 l10n |
| `WebDavEndpoint.normalize` / `isPrivateOrLocalHost` | `lib/app/webdav/webdav_models.dart` | 集合 URL 规范化、私网 HTTP 主机判定与传输策略 |
| `parseWebDavPropfind` / `webDavBackupsToPrune` | `webdav_client.dart` / `webdav_models.dart` | DAV multistatus 解析、按 scope/时间选择待清理自动备份 |
| `normalizeIconKey` | `lib/app/icons/icon_packs.dart` | 图标匹配规范化（小写 + 去非字母数字） |
| `kcCodeEffectOf` | `lib/app/common_widgets_display.dart` | 把偏好里的 `CodeAnimation` 映射成 `KcCodeEffect` |
| `compareVersions` | `lib/app/update/update_checker.dart` | 语义化版本比较 |
| `kcLayoutHiddenOtp` | `lib/app/common_widgets_display.dart` | 隐藏验证码的几何圆布局（尺寸与圆点矩形列表） |
| `kcContrastRatio` / `kcOnColor` / `kcEnsureContrast` | `lib/app/app_theme.dart` | WCAG 对比度计算、黑/白前景选择与主色明度校正 |
| `kcSecondaryTextColor` / `kcMutedTextColor` | `lib/app/app_theme.dart` | 次级与辅助文字的统一高对比度令牌 |
| `normalizeNavTabOrder` / `normalizeHiddenNavTabs` / `reorderNavTabs` / `visibleNavTabs` | `lib/app/models/preferences.dart` | 底部导航页签顺序/隐藏项整理与最终可见页签（设置固定最后且始终保留） |
