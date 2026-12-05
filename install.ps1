# Trình cài đặt chuỗi công cụ Zek (zekup) cho Windows.
#
#   irm https://zek-lang.org/install.ps1 | iex
#   & ([scriptblock]::Create((irm https://zek-lang.org/install.ps1))) -Version 1.0.0
#   & ([scriptblock]::Create((irm https://zek-lang.org/install.ps1))) -Uninstall
#
# Tải zek-lang-v<version>-Windows-x86_64.zip và SHA256SUMS, xác minh mã băm
# SHA-256 trước khi giải nén vào %USERPROFILE%\.zek và cập nhật PATH người dùng.
param(
  [string]$Version = '1.0.0',
  [string]$Prefix = "$env:USERPROFILE\.zek",
  [string]$Channel = 'stable',
  [switch]$Uninstall
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Base = if ($env:ZEK_DOWNLOAD_BASE) { $env:ZEK_DOWNLOAD_BASE } else { 'https://zek-lang.org/releases' }
$Version = $Version.TrimStart('v')
if ($Version -notmatch '^[A-Za-z0-9.-]+$') { throw "Phiên bản không hợp lệ: $Version" }
if ($Channel -notmatch '^[a-z0-9_-]+$') { throw "Tên kênh không hợp lệ: $Channel" }

$BinDir = Join-Path $Prefix 'bin'
$ChanDir = Join-Path $Prefix "toolchains\$Channel"

function Remove-FromUserPath([string]$dir) {
  $p = [Environment]::GetEnvironmentVariable('Path', 'User')
  if ($p) {
    $kept = ($p -split ';') | Where-Object { $_ -and ($_.TrimEnd('\') -ne $dir.TrimEnd('\')) }
    [Environment]::SetEnvironmentVariable('Path', ($kept -join ';'), 'User')
  }
}

if ($Uninstall) {
  if (Test-Path -LiteralPath $ChanDir) {
    Remove-Item -LiteralPath $ChanDir -Recurse -Force
  }
  Remove-FromUserPath $BinDir
  Write-Host "zekup: đã gỡ kênh $Channel khỏi $Prefix"
  return
}

$work = Join-Path ([IO.Path]::GetTempPath()) ('zekup-get-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $work | Out-Null
try {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $archive = "zek-lang-v$Version-Windows-x86_64.zip"
  $url = "$Base/v$Version"
  $zip = Join-Path $work $archive
  $sums = Join-Path $work 'SHA256SUMS'
  Write-Host "zekup: đang tải $url/$archive"
  Invoke-WebRequest -UseBasicParsing -Uri "$url/$archive" -OutFile $zip
  Invoke-WebRequest -UseBasicParsing -Uri "$url/SHA256SUMS" -OutFile $sums

  $expected = $null
  foreach ($line in Get-Content -LiteralPath $sums) {
    $parts = $line.Trim() -split '\s+', 2
    if ($parts.Length -eq 2 -and $parts[1] -eq $archive) { $expected = $parts[0].ToLower() }
  }
  if (-not $expected) { throw "$archive không có trong SHA256SUMS" }
  $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.ToLower()
  if ($expected -ne $actual) { throw "Sai mã băm SHA-256: kỳ vọng $expected, thực tế $actual" }
  Write-Host "zekup: SHA-256 hợp lệ ($actual)"

  $extractDir = Join-Path $work 'src'
  Expand-Archive -LiteralPath $zip -DestinationPath $extractDir -Force
  $srcBin = Join-Path $extractDir 'zek-lang\bin'
  if (-not (Test-Path -LiteralPath $srcBin)) { $srcBin = Join-Path $extractDir 'bin' }
  if (-not (Test-Path -LiteralPath $srcBin)) { throw 'Cấu trúc gói phát hành không hợp lệ' }

  $chanBin = Join-Path $ChanDir 'bin'
  New-Item -ItemType Directory -Force -Path $chanBin | Out-Null
  New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
  Get-ChildItem -LiteralPath $srcBin -File | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $chanBin $_.Name) -Force
    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $BinDir $_.Name) -Force
  }
  Set-Content -LiteralPath (Join-Path $Prefix 'default') -Value $Channel -Encoding Ascii
  $manifest = "{`"channel`":`"$Channel`",`"version`":`"$Version`",`"sha256`":`"$actual`"}"
  Set-Content -LiteralPath (Join-Path $ChanDir 'manifest.json') -Value $manifest -Encoding Utf8

  $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
  $entries = if ($userPath) { $userPath -split ';' } else { @() }
  if (-not ($entries | Where-Object { $_.TrimEnd('\') -eq $BinDir.TrimEnd('\') })) {
    [Environment]::SetEnvironmentVariable('Path', (($entries + $BinDir) | Where-Object { $_ }) -join ';', 'User')
    Write-Host "zekup: đã thêm $BinDir vào PATH người dùng; hãy mở terminal mới"
  }
  Write-Host "zekup: đã cài đặt Zek v$Version thành công"
} finally {
  Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
