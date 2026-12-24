# Dependabot pub 升级与 Flutter SDK 锁文件一致性

> 状态：implemented（2026-12-24）
>
> 结论：Dependabot 生成的 `pubspec.lock` 不保证符合仓库固定 Flutter SDK 的传递依赖约束。pub 依赖 PR 合并前必须用固定 Flutter 版本运行 `flutter pub get --enforce-lockfile`；不一致时由该版本 `flutter pub get` 重新生成并提交锁文件。

## 1. 背景

- 2026-12-24 合并 Dependabot 的 pub 分组升级 [PR #18](https://github.com/LumiDesk/keycase/pull/18)。改动只有 [pubspec.yaml](../../../pubspec.yaml) 与 [pubspec.lock](../../../pubspec.lock)，5 个直接依赖均为 minor/patch，PR `verify` 通过且状态为 `CLEAN` + `MERGEABLE`，以 merge commit `5daa928` 合并。该次 [main CI](https://github.com/LumiDesk/keycase/actions/runs/51570591695) 全绿。
- 合并后本地执行 `flutter pub get`，`pubspec.lock` 被改写：`test_api` 从 0.7.14 变为 0.7.12，并移除 `listen 1.0.1`。项目固定的 Flutter 3.47.2 中，`flutter_test` 的 SDK 依赖固定为 `test_api: 0.7.12`。
- 该次 main CI 的 `Install dependencies` 日志也出现同样的两处变化。CI 执行普通 `flutter pub get` 且不检查工作树，因此 PR 的 `verify` 与 main CI 全绿没有暴露锁文件失配。
- 因此，Dependabot 解析出的锁文件不能视为固定 Flutter 工具链的解析结果。

## 2. 备选方案

- **保留 Dependabot 的锁文件，让每次 `flutter pub get` 现场重算。** 否掉：锁文件不可复现，每个新检出的本地与 CI 上 `flutter pub get` 都会改写它，隐藏的依赖漂移不会被绿色 CI 拦住。
- **手改 `pubspec.lock` 中失配的条目。** 否掉：项目禁止手改锁文件，锁文件包含解析生成的完整性哈希，必须由 pub 工具生成。
- **在 `pubspec.yaml` 额外声明 `test_api` 固定版本。** 否掉：它是由 Flutter SDK 固定的测试传递依赖，额外声明会把 SDK 自身的约束复制进项目，SDK 升级时还要同步维护。

## 3. 决定

- 锁文件以项目固定 Flutter 3.47.2 的实际解析为准。[PR #30](https://github.com/LumiDesk/keycase/pull/30) 仅改 `pubspec.lock`，提交 `c0e6ed7`，以 merge commit `2337bc0` 合并。锁文件现在固定 `test_api 0.7.12`，不含 `listen`。
- 合并流程增加检查：[AGENTS.md](../../../AGENTS.md) 的「合并与依赖更新」和 [merge-pr skill](../../skills/merge-pr/SKILL.md) 要求，pub 依赖 PR 合并前用固定 Flutter 版本运行 `flutter pub get --enforce-lockfile`；必须通过且不改写锁文件，不一致时由该版本 `flutter pub get` 重新生成并提交锁文件，重新检查后再合并。
- 当前口径同步到 [tech-decisions](../../../docs/dev/tech-decisions.md) 的「工具链与依赖」。

## 4. 代价与风险

- pub 依赖 PR 合并前多一步本地验证；锁文件失配时多一个锁文件同步提交。
- 防线目前位于合并流程；CI 的安装命令仍是普通 `flutter pub get`，没有强制锁文件，因此不能只凭绿色 CI 判断锁文件一致。
- 升级固定 Flutter 版本时，SDK 自带的固定依赖可能正常变化；届时应使用新的固定版本重新生成并验证锁文件，不把旧测试依赖当成永久约束。

## 5. 验证方式

- 在合并后的 `main` 执行 `flutter pub get --enforce-lockfile` 成功（`Got dependencies!`），随后 `git status --short` 为空；锁文件保持 `test_api 0.7.12` 且不含 `listen`。
- PR #30 的 `verify` 通过（2 分 37 秒）；合并后的 [main CI](https://github.com/LumiDesk/keycase/actions/runs/51572547607) 通过（4 分 2 秒），包含格式检查、analyze、测试、debug APK、release APK 与 ABI 校验。
- 最终 `main` 为 `2337bc0`，本地与 `origin/main` 同步且工作区干净。
