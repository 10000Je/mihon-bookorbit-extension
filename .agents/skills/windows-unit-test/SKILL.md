---
name: windows-unit-test
description: >-
  Run and troubleshoot local JVM unit tests on Windows PowerShell in this
  repository while keeping LiveServerTest excluded and avoiding forbidden
  emulator, device, or APK assembly steps.
---

# Windows Unit Test Runbook

Use this skill whenever asked to verify the codebase or run the default local JVM unit tests on Windows.

## Steps

1. Check the local Windows toolchain and Android SDK 36 configuration:
   ```powershell
   .\scripts\check-env.ps1
   ```
2. Run the default unit test suite (excluding `LiveServerTest` per `app/build.gradle.kts` and `AGENTS.md`):
   ```powershell
   .\gradlew.bat :app:testDebugUnitTest
   ```
   Use `--rerun` when you need a fresh uncached test execution.
3. Verify `LiveServerTest` did not execute and inspect the results:
   - HTML report: `app\build\reports\tests\testDebugUnitTest\index.html`
   - XML results: `app\build\test-results\testDebugUnitTest\`
4. Only run `:app:assembleDebug`, `:app:assembleRelease`, `:app:lintDebug`, or `LiveServerTest` if the user explicitly requests a broader verification scope.

## Windows Troubleshooting

- **PowerShell 5.1 syntax**: Never use `&&` or `||`; chain commands with `;` and check `$LASTEXITCODE`.
- **`local.properties` path escaping**: Keep `C\:/...` escaped colon and forward slashes (`sdk.dir=C\:/Users/<user>/AppData/Local/Android/Sdk`) so Gradle, Python, and Android Lint (`[PropertyEscape]`) parse the path cleanly without errors.
- **Git filemode diffs**: If `gradlew` or `scripts/*.sh` show `100755 -> 100644`, run `git config --local core.filemode false`.
- **Gradle wrapper mismatch**: `gradle/wrapper/gradle-wrapper.properties` must point to `gradle-8.14.4-bin.zip` with `distributionSha256Sum=f1771298a70f6db5a29daf62378c4e18a17fc33c9ba6b14362e0cdf40610380d`.
