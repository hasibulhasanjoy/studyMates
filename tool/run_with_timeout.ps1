param(
  [Parameter(Mandatory = $true)][int]$TimeoutSec,
  [Parameter(Mandatory = $true)][string]$Cmd
)
$outFile = [System.IO.Path]::GetTempFileName()
$errFile = [System.IO.Path]::GetTempFileName()
$p = Start-Process -FilePath "cmd.exe" -ArgumentList "/c", $Cmd `
  -NoNewWindow -PassThru -RedirectStandardOutput $outFile -RedirectStandardError $errFile
$null = $p.Handle
if (-not $p.WaitForExit($TimeoutSec * 1000)) {
  & taskkill /PID $p.Id /T /F | Out-Null
  Get-Process -Name flutter_tester, dart -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Get-Content $outFile
  Get-Content $errFile
  Write-Host "TIMEOUT: killed after $TimeoutSec s -> $Cmd"
  Remove-Item $outFile, $errFile -ErrorAction SilentlyContinue
  exit 124
}
$p.WaitForExit()
Get-Content $outFile
Get-Content $errFile
$code = $p.ExitCode
Remove-Item $outFile, $errFile -ErrorAction SilentlyContinue
exit $code
