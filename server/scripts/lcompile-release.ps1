# Configure and build the Server; do not reuse old binaries after a failed build.
#
# 本地构建刻意**不注入 uiAccess 清单**。uiAccess="true" 只在二进制拥有受信任的 Authenticode
# 签名、且装在 Windows 认可的位置时才生效；本地/测试构建只有自签名证书，带上这个清单的 exe
# 会直接启动失败（watchdog 用 ShellExecuteEx 拉起它时拿不到进程），表现为"中文输入整个坏掉"。
# 发布流程不经过本脚本：release.yml 用原始 cmake 编译，测试通过后才由
# scripts/ci/embed-server-manifest.ps1 独立注入清单，然后上传与签名。
[CmdletBinding()]
param(
    [ValidatePattern('^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?$')]
    [string]$ProductVersion = '',
    # ALL_BUILD also builds MetasequoiaImeServerTests and test_webview_contract, which the packaging
    # step deletes again. The server target already depends on the watchdog, the three panels,
    # Settings, DictionaryReplay and the OpenCC dictionaries, so it produces exactly the packaged
    # set. The test jobs still build everything by passing -Target ALL_BUILD.
    [string]$Target = 'MetasequoiaImeServer',
    # The Visual Studio generator wires ZERO_CHECK into every target, so a build regenerates itself
    # whenever CMakeLists.txt changes. Re-running configure up front only costs ~10s without
    # changing the result, so do it once and let ZERO_CHECK handle the rest.
    [switch]$Reconfigure
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$buildDirectory = Join-Path $projectRoot 'build-release'
Push-Location $projectRoot
try {
    if ($Reconfigure -or $ProductVersion -or -not (Test-Path -LiteralPath (Join-Path $buildDirectory 'CMakeCache.txt'))) {
        $cmakeArgs = @('--preset=vcpkg-release', "-DMSIME_PRODUCT_VERSION_OVERRIDE=$ProductVersion")
        cmake @cmakeArgs
        if ($LASTEXITCODE -ne 0) { throw "Server configure failed ($LASTEXITCODE)" }
    }
    cmake --build $buildDirectory --config Release --target $Target --parallel
    if ($LASTEXITCODE -ne 0) { throw "Server build failed ($LASTEXITCODE)" }
    # 构建成功即可用。这里**曾经**用 mt.exe 注入 uiAccess 清单，已移除（理由见文件头）。
} finally { Pop-Location }
