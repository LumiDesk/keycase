# Changelog

All notable user-visible changes are recorded here. Internal refactors, tests and docs are not.

## [1.2.9] - 2026-12-28

### Added

- Haptic feedback for navigation, settings, switches, menus, list items, copying and saving
  actions, QR recognition, and destructive confirmations. It is on by default and can be turned
  off in **Settings → Appearance → General → Haptic feedback**.

## [1.2.8] - 2026-12-28

### Added

- Appearance is grouped into General and Bottom navigation. Bottom navigation tabs can be reordered, and the first three tabs can be shown or hidden; Settings always comes last.
- Bottom navigation can use a floating capsule style with icon-only destinations.

### Changed

- Bottom navigation follows the selected accent color in both styles, with secondary-text colors for unselected items.

## [1.2.7] - 2026-12-28

### Changed

- Login and token detail cards now separate field rows with dividers and use more compact rows.
- Dividers inside cards now extend beneath the leading icon instead of starting to its right.
- The Home header no longer shows a subtitle line.

## [1.2.6] - 2026-12-19

### Added

- Optional WebDAV backup: test and save a connection, upload encrypted `.kcbak` backups manually, enable automatic upload while KeyCase is unlocked, keep the 10 newest automatic backups for each vault, and restore a chosen backup from Settings or the create/unlock screen.
- WebDAV connection details are protected by Android Keystore; HTTPS uses system certificate validation, while private-network HTTP requires an explicit warning confirmation.

### Changed

- Dialogs, confirmations, text/password inputs, password change, and update prompts now use the LumiDesk `solid_dialog` components with consistent opaque surfaces, readable actions, keyboard avoidance, and large-text layouts.

## [1.2.5] - 2026-12-19

### Changed

- Settings is organized into category pages for appearance, security, tokens, data and backup, and about; the icon library opens directly from Settings.
- The interface follows the Android system font. Verification codes use a compact JetBrains Mono subset for digits, uppercase letters, and spaces; the app font setting and full bundled UI font are removed.

### Fixed

- Enabled switches use a white thumb in dark mode and with bright accent colors.

## [1.2.4] - 2026-12-19

### Added

- Imported backups and Aegis exports are read through a bounded native document stream; selected files are no longer copied into the app cache.

### Changed

- Update checks and project links now use the renamed `LumiDesk/keycase` repository.
- Changing the master password now rotates the vault key and re-encrypts the vault; biometric unlock is disabled until it is enrolled again with the new password.
- Token lists keep recent and favourites-first sort orders across the whole list instead of regrouping by initial.
- Primary colours, destructive confirmations, secondary text, and letter avatars now meet readable contrast targets in both themes; several icon-only controls and verification-code actions have clearer accessibility labels.

### Fixed

- Locking during a save, delete, image pick, scan, or password change can no longer dismiss the lock screen or expose an old page; revealed passwords and codes hide again after unlock.
- Failed or stale saves keep the editor open, and double-tapping Save no longer creates duplicate entries.
- Aegis imports reject invalid Base32 secrets, report unsupported scrypt parameters separately, and no longer import when the password prompt is cancelled.
- Backup snapshots use a temporary document before their final name, protect the newly written snapshot from rotation, and report cleanup or persistent-folder permission failures instead of claiming success.
- Session switches, preference writes, clipboard timers, and token reveal state remain consistent across concurrent actions and locks.
- Verification-code timing aligns to whole-second boundaries, and invalid otpauth fields, unsupported Steam combinations, truncated Base32 keys, and oversized password-generator lengths are rejected safely.
- Scan errors no longer leave the scanner stuck; the camera can resume after unlocking, and permission errors offer retry and system settings actions.
- Invalid preferences fall back to defaults without skipping screenshot protection, and preference save failures are reported.
- Release builds contain only arm64 native libraries, and the release workflow validates tag/version metadata before publishing.

## [1.2.3] - 2026-12-15

### Changed

- Verification codes now use IBM Plex Mono, giving digits and Steam letters
  the same character width.

### Fixed

- Hidden verification codes now use evenly spaced circles centered on the
  corresponding characters instead of the smaller font bullet glyph.

## [1.2.2] - 2026-12-15

### Changed

- The bundled app font is now IBM Plex Sans SC, with Regular and Bold styles for
  Chinese and Latin text.

### Fixed

- Revealing a hidden verification code no longer changes the width of its capsule.

## [1.2.1] - 2026-12-15

### Added

- KeyCase now ships with Noto Sans SC for consistent Chinese and Latin typography across
  devices. **Settings → Appearance → App font** can switch back to the Android system font
  at any time.

## [1.2.0] - 2026-11-24

### Added

- The built-in icon set grows from 3,467 to 6,810 logos with two additional packs: full-color
  service logos from dashboard-icons and a monochrome 2FA set from aegis-icons. Every pack ships
  its license and is listed under open-source licenses in Settings.
- The icon picker labels every icon with its name and marks the pack an icon comes from.
- Settings → Icons → Browse icons opens a read-only library of every bundled icon, with search,
  a per-pack filter, and a large preview on tap.
- Codes animate when they roll over. **Settings → Tokens → Code transition** offers Dissolve
  (default), Roll, or Off; the next code fades in. System "remove animations" always wins.

### Changed

- The token page's add button now staggers its actions into place and rotates the plus into a
  cross instead of swapping icons.

### Fixed

- With "Show next code" on and codes hidden, the upcoming code now shows as dots in the same
  grouping instead of disappearing.

## [1.1.1] - 2026-11-05

### Added

- A favourite star in the detail header for both logins and tokens.

### Changed

- Notes are shown as a full-height block that can be selected and copied by long-press, instead of a two-line row with a copy button.
- The notes field in the editor grows with its content instead of stopping at four lines.
- Detail page cards and section labels line up with the home and settings screens.
- Toggling a favourite no longer shows a feedback message; the star changes immediately.

### Fixed

- The token detail page no longer repeats the "Notes" heading.

## [1.1.0] - 2026-11-03

### Added

- Restore an encrypted backup directly from the unlock or create screen, and delete the local vault
  without unlocking first.
- Tokens can store notes; logins support multiple URLs.
- Steam QR codes are recognised, including links that mark the encoder as `steam`.
- Copied passwords and codes are cleared from the clipboard after 60 seconds (can be disabled).
- Screenshot protection is enabled by default (can be disabled).
- An open-source licenses entry in Settings.

### Changed

- The vault payload is `schemaVersion 2`: login and token fields are stored in separate,
  mutually exclusive objects.
- Unlocking the vault after a backup restore disables fingerprint unlock until it is enabled again.
- Automatic snapshots are written only after content changes, at most once per minute, and only
  files named `keycase-*.kcbak` are rotated.

### Fixed

- Locking during a save no longer restores the vault session or decrypted data in memory.
- Rapid consecutive edits no longer lose updates.
- The editor's system back gesture now asks before discarding changes.
- Malformed or hostile backup headers can no longer force an unbounded Argon2id allocation.
- TOTP parameters are validated before use, so a damaged token cannot crash the list.
- Importing a backup clears the stale Keystore-wrapped vault key.
- Token codes no longer sit in an oversized capsule or align toward the top of the row.
- The fingerprint prompt uses the selected app language and no longer repeats the same
  sentence as title, hint, and reason.
- The bottom feedback pill follows the light/dark theme instead of always being dark in light mode.
- Feedback messages keep the selected language when the device locale includes a region
  (`zh_CN`, `en_US`).
- The fingerprint switch is disabled when the device has no usable biometric hardware or enrollment.
- “Check for updates” shows an inline spinner and cannot be triggered twice while running.

## [1.0.7] - 2026-11-03

### Changed

- The login editor keeps a single random-password button in the password field instead of
  repeating it below the field.

### Fixed

- Scanning a token QR no longer saves it immediately: the scanned data now opens in the
  new-token editor, and the token is written only after you tap Save.
- Unlocking now returns to the screen and tab you were on before locking instead of the
  Home tab.

## [1.0.6] - 2026-11-02

### Added

- About now links to the public GitHub repository.

### Changed

- The trash row in Settings shows "共 N 条" or "暂无" instead of a bare number.

### Fixed

- Exporting an encrypted backup now opens Android's system save dialog and writes through SAF;
  choosing a destination no longer fails with "backup operation failed".

## [1.0.5] - 2026-11-02

### Fixed

- Pressing back on a non-home tab now returns to Home instead of closing the app.
- Pressing back on Home now shows a "press back again to exit" hint; the app closes only on a
  second back press within two seconds.

## [1.0.4] - 2026-11-02

### Added

- The token tab's add button now expands into "scan" and "manual" actions instead of opening a
  bottom sheet.
- The icon picker can browse and search the complete bundled icon pack instead of the first 120
  results.

### Changed

- Every static single-choice menu now uses the same anchored menu; editor advanced settings no
  longer open a bottom-sheet option list.

### Fixed

- The unlock screen now prompts for fingerprint automatically when biometric unlock is enabled.
- Hidden token codes show exactly one dot per digit and keep the next code hidden until revealed.
- Tapping a hidden token code reveals and copies it; tapping elsewhere or waiting 10 seconds hides
  it again.
- Tapping a search result now opens the item detail instead of only closing search.
- Trash timestamps such as "5 minutes ago" now follow the selected app language.

### Security

- Locking now closes any open detail/editor screens and drops the decrypted vault data from
  memory immediately, in addition to zeroing the vault key.

## [1.0.3] - 2026-11-02

### Fixed

- Home empty-state card had lost its horizontal margins and stretched edge to edge.

### Changed

- "Check for updates" no longer shows the redundant "only contacts GitHub when tapped" line.
