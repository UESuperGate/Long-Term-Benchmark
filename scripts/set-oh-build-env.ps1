$ErrorActionPreference = "Stop"

$devecoRoot = "C:\Program Files\Huawei\DevEco Studio"
$openHarmonySdk = if ($env:OHOS_BASE_SDK_HOME) { $env:OHOS_BASE_SDK_HOME } else { "D:\Envs\OpenHarmony\Sdk" }
$harmonySdk = if ($env:LTB_HARMONY_SDK_HOME) { $env:LTB_HARMONY_SDK_HOME } elseif ($env:DEVECO_SDK_HOME) { $env:DEVECO_SDK_HOME } else { "D:\Envs\Huawei\Sdk" }
$androidSdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } elseif ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { "D:\Envs\Android\Sdk" }
$androidAvd = if ($env:ANDROID_AVD_HOME) { $env:ANDROID_AVD_HOME } else { "D:\Envs\Android\avd" }
$sdkVersion = "23"
$hdcPath = Join-Path $harmonySdk "default\openharmony\toolchains\hdc.exe"
if (-not (Test-Path -LiteralPath $hdcPath)) {
  $hdcPath = Join-Path $openHarmonySdk "$sdkVersion\toolchains\hdc.exe"
}

$toolPaths = @(
  "$devecoRoot\tools\ohpm\bin",
  "$devecoRoot\tools\hvigor\bin",
  "$devecoRoot\tools\node",
  "$harmonySdk\default\openharmony\toolchains",
  "$openHarmonySdk\$sdkVersion\toolchains",
  "$androidSdk\platform-tools",
  "$androidSdk\emulator"
)

foreach ($path in $toolPaths) {
  if (-not (Test-Path -LiteralPath $path)) {
    throw "Required tool path is missing: $path"
  }
}

# HarmonyOS hvigor requires openharmony/{ets,js,native,previewer,toolchains} oh-uni-package.json
$harmonyNativePkg = Join-Path $harmonySdk "default\openharmony\native\oh-uni-package.json"
if (-not (Test-Path -LiteralPath $harmonyNativePkg)) {
  $studioNative = Join-Path $devecoRoot "sdk\default\openharmony\native"
  throw "Required Harmony SDK component missing: $harmonyNativePkg (empty/incomplete openharmony/native). Repair by installing Native via DevEco SDK Manager or junction/copy from $studioNative"
}

$env:DEVECO_SDK_HOME = $harmonySdk
$env:LTB_HARMONY_SDK_HOME = $harmonySdk
$env:HOS_SDK_HOME = $harmonySdk
$env:OHOS_SDK_HOME = $openHarmonySdk
$env:OHOS_BASE_SDK_HOME = $openHarmonySdk
$env:HARMONYOS_SDK_HOME = $harmonySdk
$env:OHOS_NATIVE_SDK = Join-Path $harmonySdk "default\openharmony\native"
$env:HDC_BIN = $hdcPath
$env:ANDROID_HOME = $androidSdk
$env:ANDROID_SDK_ROOT = $androidSdk
$env:ANDROID_AVD_HOME = $androidAvd
$temurin = "D:\longterm_benchmark\.tools\temurin17\jdk-17.0.21.1+2"
$env:JAVA_HOME = if (Test-Path (Join-Path $temurin "bin\java.exe")) { $temurin } else { Join-Path $devecoRoot "jbr" }
$env:NODE_HOME = Join-Path $devecoRoot "tools\node"

$existing = $env:Path -split ';' | Where-Object { $_ }
$prefix = $toolPaths | Where-Object { $existing -notcontains $_ }
$env:Path = (($prefix + $existing) -join ';')

Write-Host "OpenHarmony/Android build environment is ready for SDK $sdkVersion."
Write-Host "ANDROID_HOME: $env:ANDROID_HOME"
Write-Host "DEVECO_SDK_HOME: $env:DEVECO_SDK_HOME"
Write-Host "OHOS_BASE_SDK_HOME: $env:OHOS_BASE_SDK_HOME"
Write-Host "ohpm:    $((Get-Command ohpm).Source)"
Write-Host "hvigorw: $((Get-Command hvigorw).Source)"
Write-Host "node:    $((Get-Command node).Source)"
Write-Host "hdc:     $((Get-Command hdc).Source)"
Write-Host "adb:     $((Get-Command adb).Source)"
