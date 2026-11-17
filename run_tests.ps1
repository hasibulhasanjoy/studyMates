# run_tests.ps1
#
# Cross-platform test runner with an external process timeout.
#
# Usage:
#   .\run_tests.ps1
#
# Runs: flutter test --fail-fast --reporter expanded
# with a 3-minute (180s) overall execution limit.
#
# If the process exceeds the limit, it is terminated and the script exits
# with a non-zero code. Test failures are propagated (non-zero exit code).
#
# This guards against Flutter processes that hang during compilation,
# startup, or outside the test runner — timeouts in dart_test.yaml only
# protect individual tests inside the test runner.

$TimeoutSeconds = 180 

Write-Host "Running: flutter test --fail-fast --reporter expanded" -ForegroundColor Cyan
Write-Host "Overall timeout: $TimeoutSeconds seconds" -ForegroundColor Cyan
Write-Host ""

$proc = Start-Process -FilePath "flutter" `
    -ArgumentList "test", "--fail-fast", "--reporter", "expanded" `
    -NoNewWindow -PassThru

# WaitForExit returns $true if the process exited within the timeout,
# $false if the timeout was reached before exit.
$exited = $proc.WaitForExit($TimeoutSeconds * 1000)

if (-not $exited) {
    # Process did not finish in time — kill it
    Write-Host ""
    Write-Host "ERROR: Test run exceeded $TimeoutSeconds seconds. Terminating process." -ForegroundColor Red
    Stop-Process -InputObject $proc -Force
    exit 1
}

if ($proc.ExitCode -ne 0) {
    Write-Host ""
    Write-Host "Test run failed with exit code $($proc.ExitCode)." -ForegroundColor Red
    exit $proc.ExitCode
}

Write-Host ""
Write-Host "All tests passed." -ForegroundColor Green
exit 0