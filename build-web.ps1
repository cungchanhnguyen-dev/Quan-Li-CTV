# Build ban web (WebAssembly) cua S Studio va gom ket qua vao dist\web, san sang chep len hosting tinh.
#
#   .\build-web.ps1                  # dung config\app-config.json (Supabase that)
#   .\build-web.ps1 -Local           # dung backend thu nghiem cuc bo (dev\local-backend\.data\app-config.json)
#   .\build-web.ps1 -Config <file>   # dung file cau hinh khac
#
# Cau hinh backend (URL + anon key) duoc NHUNG vao ban web luc build. Khong bao gio dua service_role key vao file cau hinh.
param(
    [string]$Config = "",
    [switch]$Local,
    [string]$Qt = "C:\Qt\6.8.3",
    [string]$QtTools = "C:\Qt\Tools",
    [string]$Emsdk = "C:\Qt\emsdk"
)
$ErrorActionPreference = "Stop"
$root = $PSScriptRoot

if ($Local) { $Config = Join-Path $root "dev\local-backend\.data\app-config.json" }
elseif (-not $Config) { $Config = Join-Path $root "config\app-config.json" }
if (-not (Test-Path $Config)) {
    throw "Khong thay file cau hinh: $Config. Tao tu config\app-config.example.json (xem README), hoac chay voi -Local."
}
$Config = (Resolve-Path $Config).Path
$settings = Get-Content $Config -Raw | ConvertFrom-Json
# Ban web la cong khai: ai cung doc duoc khoa nhung ben trong. Chan nham khoa quan tri (service_role / secret).
$key = [string]$settings.supabaseAnonKey
$role = ""
$parts = $key.Split(".")
if ($parts.Count -eq 3) {
    $payload = $parts[1].Replace("-", "+").Replace("_", "/")
    $payload += "=" * ((4 - $payload.Length % 4) % 4)
    try { $role = ([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($payload)) | ConvertFrom-Json).role } catch {}
}
if ($role -eq "service_role" -or $key.StartsWith("sb_secret_")) {
    throw "File cau hinh dang chua khoa quan tri (service_role / secret). Ban web chi duoc dung anon (publishable) key."
}

$node = Get-ChildItem (Join-Path $Emsdk "node") -Directory | Select-Object -First 1
$python = Get-ChildItem (Join-Path $Emsdk "python") -Directory | Select-Object -First 1
$env:EMSDK = $Emsdk.Replace("\", "/")
$env:EMSDK_NODE = Join-Path $node.FullName "node.exe"
$env:EMSDK_PYTHON = Join-Path $python.FullName "python.exe"
$env:Path = "$Emsdk;$Emsdk\upstream\emscripten;$($node.FullName);$QtTools\CMake_64\bin;$QtTools\Ninja;$QtTools\mingw1310_64\bin;$env:Path"

Push-Location $root
try {
    & "$Qt\wasm_singlethread\bin\qt-cmake.bat" -S . -B build\wasm -G Ninja -DCMAKE_BUILD_TYPE=Release `
        "-DQT_HOST_PATH=$Qt\mingw_64" "-DSSTUDIO_CONFIG_FILE=$($Config.Replace('\', '/'))"
    if ($LASTEXITCODE -ne 0) { throw "Cau hinh CMake that bai." }
    cmake --build build\wasm
    if ($LASTEXITCODE -ne 0) { throw "Build that bai." }

    New-Item -ItemType Directory -Force dist\web | Out-Null
    Get-ChildItem dist\web -File | Remove-Item -Force
    Copy-Item web\index.html, web\respond.html, build\wasm\SStudioCTV.js, build\wasm\SStudioCTV.wasm, build\wasm\qtloader.js dist\web
    # Gan ma ban build vao ten file ung dung trong index.html: ban moi co dia chi moi nen trinh duyet khong dung ban cu da luu.
    $indexFile = Join-Path $root "dist\web\index.html"
    $stamp = Get-Date -Format "yyyyMMddHHmmss"
    [IO.File]::WriteAllText($indexFile, [IO.File]::ReadAllText($indexFile).Replace("__BUILD__", $stamp))
    # Trang phan hoi loi moi (respond.html) la trang tinh rieng, khong tai ung dung: can cung dia chi may chu + anon key.
    $respondConfig = @{ supabaseUrl = [string]$settings.supabaseUrl; supabaseAnonKey = $key } | ConvertTo-Json -Compress
    [IO.File]::WriteAllText((Join-Path $root "dist\web\respond-config.js"), "// Cau hinh DU PHONG nhung luc build. Tren may chu rieng, backend tu phat file nay tai /app/respond-config.js (xem DEPLOY.md); khong can sua.`nwindow.SSTUDIO_CONFIG = $respondConfig;`n")
}
finally { Pop-Location }

""
"Ban web da san sang trong: $root\dist\web"
Get-ChildItem (Join-Path $root "dist\web") | ForEach-Object { "  {0,-18} {1,8:n1} MB" -f $_.Name, ($_.Length / 1MB) }
"May chu duoc nhung:     $($settings.supabaseUrl)"
if ($settings.supabaseUrl -match "127\.0\.0\.1|localhost") {
    "Day la ban THU voi backend cuc bo. Mo: http://127.0.0.1:54321/app/index.html (khi backend cuc bo dang chay)."
} else {
    "Chep toan bo thu muc dist\web len hosting tinh (HTTPS)."
}
