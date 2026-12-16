param([string]$ConfigFile = 'config/supabase.local.json')
$ErrorActionPreference = 'Stop'
$taskRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
Set-Location -LiteralPath $taskRoot
$taskConfig = Get-Content -LiteralPath $ConfigFile -Raw | ConvertFrom-Json
$taskAllowed = @('DEMO_MODE','BACKEND','SUPABASE_URL','SUPABASE_PUBLISHABLE_KEY','MAP_TILE_URL')
if (@($taskConfig.PSObject.Properties.Name | Where-Object { $_ -notin $taskAllowed }).Count) {
  throw 'Web chỉ được build với cấu hình public; không thêm thông tin test hoặc server key.'
}
flutter build web --release --base-href /duolet/ --dart-define-from-file=$ConfigFile
if ($LASTEXITCODE) { throw 'Web build failed.' }
$taskPublish = [IO.Path]::GetFullPath((Join-Path $taskRoot 'build/pages-publish'))
if (-not $taskPublish.StartsWith($taskRoot + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid publish directory.' }
if (-not (Test-Path -LiteralPath $taskPublish)) {
  git clone --depth 1 --branch gh-pages https://github.com/Phongdzvclk4/duolet.git $taskPublish
  if ($LASTEXITCODE) { throw 'Cannot clone publishing branch.' }
}
$taskGitRoot = git -C $taskPublish rev-parse --show-toplevel
if ([IO.Path]::GetFullPath($taskGitRoot) -ne $taskPublish) { throw 'Publishing checkout is invalid.' }
# Replace only generated files in this separate publishing checkout.
git -C $taskPublish rm -r --ignore-unmatch -- . | Out-Null
Get-ChildItem -LiteralPath (Join-Path $taskRoot 'build/web') -Force |
  Where-Object { $_.Name -ne '.git' } |
  ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $taskPublish -Recurse -Force }
New-Item -ItemType File -Path (Join-Path $taskPublish '.nojekyll') -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $taskRoot 'docs/duolet-qr.png') -Destination (Join-Path $taskPublish 'duolet-qr.png') -Force
git -C $taskPublish add .
git -C $taskPublish diff --cached --quiet
if ($LASTEXITCODE -eq 1) {
  git -C $taskPublish -c user.name='duolet deploy' -c user.email='deploy@users.noreply.github.com' commit -m 'Update duolet mobile web trial'
  if ($LASTEXITCODE) { throw 'Publish commit failed.' }
  git -C $taskPublish push origin gh-pages
  if ($LASTEXITCODE) { throw 'Publish push failed.' }
}
Write-Output 'https://phongdzvclk4.github.io/duolet/'
