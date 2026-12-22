$p = 'android/app/src/main/AndroidManifest.xml'
$t = Get-Content $p -Raw
if ($t -notmatch 'permission.INTERNET') {
  $line = '    <uses-permission android:name="android.permission.INTERNET"/>'
  $t = [regex]::Replace($t, '<manifest[^>]*>', { param($m) $m.Value + "`n" + $line })
  Set-Content -Path $p -Value $t
  Write-Host 'INTERNET permission added.'
} else {
  Write-Host 'INTERNET permission already present.'
}
