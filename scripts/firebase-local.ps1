param([ValidateSet('start', 'rules', 'app')][string]$Mode = 'start')
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path -Parent $PSScriptRoot)
$firebaseCli = Join-Path $env:APPDATA 'npm\firebase.cmd'
if (-not (Test-Path -LiteralPath $firebaseCli)) { throw 'Cài Firebase CLI: npm install -g firebase-tools' }
$studioJdk = 'C:\Program Files\Android\Android Studio\jbr'
if (Test-Path -LiteralPath "$studioJdk\bin\java.exe") {
  $env:JAVA_HOME = $studioJdk
  $env:PATH = "$studioJdk\bin;$env:PATH"
}
switch ($Mode) {
  'rules' { & $firebaseCli emulators:exec --project demo-annrh --only firestore,storage 'npm --prefix functions test' }
  'app' { & $firebaseCli emulators:exec --project demo-annrh --only auth,functions,firestore,storage 'flutter test integration_test/firebase_flow_test.dart -d emulator-5554 --dart-define=DEMO_MODE=false --dart-define=USE_FIREBASE_EMULATORS=true' }
  'start' { & $firebaseCli emulators:start --project demo-annrh --only auth,functions,firestore,storage }
}
exit $LASTEXITCODE
