param(
    [int]$Jobs = 8
)

$ErrorActionPreference = "Stop"
$gdext = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$llamaSrc = Join-Path $gdext "deps\llama.cpp"
$buildDir = Join-Path $gdext "_build\llama-windows"

$vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
if (-not (Test-Path -LiteralPath $vswhere)) { throw "vswhere.exe not found" }
$vsPath = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vsPath) { throw "Visual Studio C++ tools not found" }
$vcvars = Join-Path $vsPath "VC\Auxiliary\Build\vcvars64.bat"
if (-not (Test-Path -LiteralPath $vcvars)) { throw "vcvars64.bat not found" }

if (-not (Get-Command ninja.exe -ErrorAction SilentlyContinue)) {
    $candidate = Join-Path $env:APPDATA "Python\Python313\Scripts\ninja.exe"
    if (Test-Path -LiteralPath $candidate) {
        $env:Path = (Split-Path $candidate) + ";" + $env:Path
    } else {
        throw "ninja.exe not found in PATH"
    }
}

$cmakeArgs = @(
    "-S", "`"$llamaSrc`"",
    "-B", "`"$buildDir`"",
    "-G", "Ninja",
    "-DCMAKE_BUILD_TYPE=Release",
    "-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded",
    "-DCMAKE_POLICY_DEFAULT_CMP0091=NEW",
    "-DBUILD_SHARED_LIBS=OFF",
    "-DLLAMA_BUILD_IS_DEV=OFF",
    "-DLLAMA_BUILD_TESTS=OFF",
    "-DLLAMA_BUILD_EXAMPLES=OFF",
    "-DLLAMA_BUILD_TOOLS=OFF",
    "-DLLAMA_BUILD_SERVER=OFF",
    "-DLLAMA_BUILD_APP=OFF",
    "-DLLAMA_BUILD_COMMON=OFF",
    "-DLLAMA_BUILD_MTMD=OFF",
    "-DGGML_NATIVE=OFF",
    "-DGGML_CCACHE=OFF",
    "-DGGML_OPENMP=OFF",
    "-DGGML_BACKEND_DL=OFF",
    "-DGGML_CPU_REPACK=ON"
)
$command = "call `"$vcvars`" >nul && cmake $($cmakeArgs -join ' ') && cmake --build `"$buildDir`" --target llama -j $Jobs"
& cmd.exe /c $command
if ($LASTEXITCODE -ne 0) { throw "llama.cpp build failed with exit code $LASTEXITCODE" }
Write-Output "llama.cpp static libraries built in $buildDir"
