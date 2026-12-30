param(
  [int]$WaitMs = 15000,
  [string]$Tap = '',
  [switch]$NoBuild
)

# Tinydroid debug smoke test for alex-store-app (Flutter).
# Framework implementation: D:\GitHub-Projects\Alex-Agent-Framework\scripts\tinydroid-smoke.ps1
$framework = 'D:\GitHub-Projects\Alex-Agent-Framework\scripts\tinydroid-smoke.ps1'
& $framework `
  -ProjectDir (Join-Path $PSScriptRoot '..') `
  -ApkCandidates @('build\app\outputs\flutter-apk\app-debug.apk', 'build\app\outputs\apk\debug\app-debug.apk') `
  -BuildCommand 'flutter build apk --debug' `
  -BuildWorkDir '' `
  -WaitMs $WaitMs `
  -Tap $Tap `
  -NoBuild:$NoBuild
exit $LASTEXITCODE
