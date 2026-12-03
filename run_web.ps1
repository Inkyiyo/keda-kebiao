$ErrorActionPreference = "Stop"
$env:PATH = "C:\Users\sekai\.local\flutter\bin;$env:PATH"
$env:PUB_HOSTED_URL = "https://pub.flutter-io.cn"
$env:FLUTTER_STORAGE_BASE_URL = "https://storage.flutter-io.cn"

Set-Location $PSScriptRoot
if (-not (Test-Path "web\index.html")) {
  flutter create --platforms=web,android,windows --no-overwrite .
}
flutter run -d chrome
