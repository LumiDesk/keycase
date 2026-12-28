# 架构导览

执行规则以 [AGENTS.md](../../AGENTS.md) 为准；本文件只做源码导航。

KeyCase 只交付 Android，权威数据是应用私有目录里的单个加密容器 `vault.kcv`。
`main.dart` 创建 `KeyCaseController` 并等待 `bootstrap()`，随后把
`KeyCaseScope` 注入组件树；页面从 Controller 读状态、调方法，不接触文件与 Keystore。

| 领域 | 源码 |
|---|---|
| 容器格式与编解码 | `lib/app/vault/vault_container.dart`、`vault_migrations.dart` |
| 文件仓库与会话 | `lib/app/vault/vault_repository.dart`（原子写、写互斥、isolate KDF） |
| 本地备份 | `lib/app/vault/backup_service.dart`（快照轮转、SAF 导出/导入） |
| WebDAV 连接与协议 | `lib/app/webdav/webdav_models.dart`、`webdav_client.dart`（地址/私网 HTTP 策略、DNS 无关的主机校验、PROPFIND XML、有界传输、取消与不跟随重定向） |
| WebDAV 备份与凭据 | `lib/app/webdav/webdav_backup_service.dart`、`webdav_credential_store.dart`（测试探针、上传核验与轮转、下载校验、Keystore 凭据端口） |
| WebDAV 协调 | `lib/app/webdav/webdav_sync_coordinator.dart`、`keycase_webdav_ops.dart`（单 worker、latest-wins、pending/暂停、锁屏取消、手动操作互斥） |
| 查询与排序 | `lib/app/vault/vault_query.dart` |
| 加密原语 | `lib/app/crypto/`（Argon2id、AES-GCM、Base32、安全随机） |
| 令牌计算 | `lib/app/otp/otp.dart`、`otp_clock.dart`（全应用唯一 ticker） |
| 第三方导入 | `lib/app/import/`（otpauth、Aegis、Google 迁移、合并去重） |
| 模型 | `lib/app/models/`，`models.dart` 是稳定 barrel；v2 用互斥的 `LoginData` / `TokenData` |
| 状态 | `keycase_controller.dart` + `keycase_controller_ops.dart` / `keycase_webdav_ops.dart`（extension）、`keycase_state.dart`、`keycase_scope.dart`；Controller 内串行写队列，WebDAV 另有不占写队列的协调器 |
| 偏好 | `lib/app/data/preferences_store.dart`（SharedPreferences 单键 JSON） |
| 安全审计 | `lib/app/security/security_audit.dart` |
| 原生能力 | `lib/app/platform/native_bridge.dart` ↔ `android/.../MainActivity.kt` + `VaultKeyStore.kt` + `WebDavCredentialStore.kt`（FLAG_SECURE、生物识别 vault key、独立 WebDAV Keystore 别名、SAF 目录、流式导入与导出文档） |
| 生物识别 | `lib/app/platform/biometric_auth.dart`（local_auth） |
| 图标 | `lib/app/icons/`（`icon_packs.dart` 多包注册表、SVG 文本缓存、品牌匹配、许可证登记） |
| 更新检查 | `lib/app/update/update_checker.dart` |
| 页面 | `lib/pages/`；共用弹层入口在 `pages/sheets.dart`；设置首页与二级页分别在 `settings_page.dart`、`settings_sections.dart`；底部导航页签设置页在 `nav_tabs_settings_page.dart`；WebDAV 设置/配置/恢复在 `webdav_settings_page.dart`、`webdav_config_dialog.dart`、`webdav_restore_page.dart` |
| 设计令牌与字体 | `lib/app/app_theme.dart`、`lib/app/app_typography.dart`（系统界面字体、验证码专用 JetBrains Mono 子集与许可证登记） |
| 轻反馈 | `lib/app/feedback.dart` |
| 触感 | `lib/app/haptics.dart`（统一入口，按当前偏好分发选择 / 轻击 / 中击三档触感） |
| 日志 | `lib/app/logging/app_logger.dart` |
| 工具函数 | `lib/app/util/`（日期、网址、密码生成） |

## 数据流

1. 启动：`bootstrap()` 读偏好 → 判断 `vault.kcv` 是否存在 → `missing` / `locked`。
2. 解锁：`VaultRepository.unlock` 在 isolate 里跑 Argon2id + AES-GCM，返回 `UnlockedVault`
   （header + vault key + `VaultData`）。
3. 修改：页面调用 Controller 的写方法 → 操作队列串行执行 → 基于执行时的最新 `VaultData`
   构造新状态 → `VaultRepository.save`（会话 epoch 校验、临时文件写完后在无 await 的提交点
   复核 epoch 并 rename）→ 更新内存状态 → 可选本地自动快照 → 标记 WebDAV pending 并交给
   同步协调器（返回不等待网络）。
4. 锁定：Repository 递增 epoch、清零 vault key；Controller 清空内存数据，并用全屏解锁路由
   盖住当前页面；在途写操作发现 epoch 变化后丢弃，不会复活会话。解锁后回到锁定前的页面。
   后台/超时由 `handleAppPaused` / `handleAppResumed` 驱动。
5. 换会话：解锁、恢复备份和改密都在 Repository 串行提交点复核并递增 epoch；Controller 也维护
   会话代数，跨 `await` 的收尾发现代数变化就丢弃。页面只能移除自己的路由，不能在锁屏
   路由位于栈顶时调用顶层 `pop/push`。系统选择器通过 `runExternalActivity` 成对登记。
6. WebDAV：解锁后从独立 Keystore 别名读取连接（只读入内存）；自动上传只在应用解锁、用户开启时
   触发，协调器单 worker 且只保留最新待传容器字节。每次上传先 `PUT` 唯一 `.kcbak` 名并做元数据
   核验，再按当前库/安装 scope 清理旧的自动备份。锁定/断开/删除库取消传输并清空内存凭据；旧会话
   的完成回调不能更新新会话状态。手动上传与远端列表/下载互斥，取消只触发 token，由传输层收尾。

## 分层边界

- **UI** 只依赖 `KeyCaseController` 与 `KeyCaseScope`，不 import 文件、Keystore 或容器实现。
- **Controller** 持有 `KeyCaseState` 与 `AppPreferences`，把 `KeyCaseError` / `KeyCaseNotice`
  交给 `messages.dart` 翻译；不直接拼用户文案。
- **Repository** 独占解锁会话、vault key 与写队列；所有落盘都经过它。
- **Container** 只负责 `KCV1` 编解码与密码学参数，不感知页面与偏好。
- **WebDAV 客户端/服务** 不依赖 Flutter UI、偏好或文件仓库：客户端只做有界 HTTP + DAV；
  备份服务只处理命名、探针、核验、轮转与下载；凭据只经原生 Keystore 端口。
