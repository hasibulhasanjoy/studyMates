param(
  [int]$TimeoutSeconds = 120,
  [Parameter(Mandatory = $true)][string]$Cmd
)
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = "powershell"
$psi.Arguments = "-NoProfile -Command `"$Cmd`""
$psi.UseShellExecute = $false
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$p = [System.Diagnostics.Process]::Start($psi)
$stdout = $p.StandardOutput.ReadToEndAsync()
$stderr = $p.StandardError.ReadToEndAsync()
if (-not $p.WaitForExit($TimeoutSeconds * 1000)) {
  Write-Host "HARD TIMEOUT after $TimeoutSeconds s. Killing process tree."
  taskkill /PID $p.Id /T /F | Out-Null
  Get-Process flutter_tester -ErrorAction SilentlyContinue | Stop-Process -Force
  exit 124
}
$p.WaitForExit()
Write-Host $stdout.Result
Write-Host $stderr.Result
exit $p.ExitCode
