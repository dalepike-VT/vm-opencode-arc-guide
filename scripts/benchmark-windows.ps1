[CmdletBinding()]
param(
  [int]$Iterations = 3,
  [switch]$SkipBuild,
  [string]$OutputDir = "benchmark-results",
  [string[]]$Services = @("opencode", "opencode-harness", "opencode-superpowers")
)

$ErrorActionPreference = "Stop"

function Write-Log {
  param([string]$Message)
  Write-Host "[benchmark] $Message"
}

function Invoke-TimedStep {
  param(
    [string]$Scenario,
    [string]$Service,
    [int]$Iteration,
    [scriptblock]$Step
  )

  $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
  $success = $true
  $exitCode = 0
  $errorText = ""

  try {
    & $Step
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
      $success = $false
    }
  } catch {
    $success = $false
    $exitCode = if ($LASTEXITCODE) { $LASTEXITCODE } else { 1 }
    $errorText = $_.Exception.Message
  } finally {
    $stopwatch.Stop()
  }

  [PSCustomObject]@{
    timestamp_utc = (Get-Date).ToUniversalTime().ToString("o")
    scenario      = $Scenario
    service       = $Service
    iteration     = $Iteration
    seconds       = [Math]::Round($stopwatch.Elapsed.TotalSeconds, 3)
    success       = $success
    exit_code     = $exitCode
    error         = $errorText
  }
}

if ($Iterations -lt 1) {
  throw "Iterations must be >= 1."
}

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
  throw "docker command not found. Install Docker Desktop and retry."
}

Write-Log "Checking Docker CLI/daemon..."
docker version | Out-Null
if ($LASTEXITCODE -ne 0) {
  throw "Docker daemon is not available. Start Docker Desktop and retry."
}

Write-Log "Checking docker compose..."
docker compose version | Out-Null
if ($LASTEXITCODE -ne 0) {
  throw "docker compose is not available."
}

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
Set-Location $repoRoot

$results = @()

if (-not $SkipBuild) {
  Write-Log "Running build benchmark (all services)..."
  $results += Invoke-TimedStep -Scenario "build_all_services" -Service "all" -Iteration 1 -Step {
    docker compose build $Services
  }
}

for ($i = 1; $i -le $Iterations; $i++) {
  foreach ($service in $Services) {
    Write-Log "Iteration $i/$Iterations - $service (TTY)"
    $results += Invoke-TimedStep -Scenario "run_version_tty" -Service $service -Iteration $i -Step {
      docker compose run --rm $service --version
    }

    Write-Log "Iteration $i/$Iterations - $service (non-TTY)"
    $results += Invoke-TimedStep -Scenario "run_version_no_tty" -Service $service -Iteration $i -Step {
      docker compose run --rm -T $service --version
    }
  }
}

$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$absOutputDir = Join-Path $repoRoot $OutputDir
New-Item -ItemType Directory -Path $absOutputDir -Force | Out-Null

$jsonPath = Join-Path $absOutputDir "windows-benchmark-$timestamp.json"
$csvPath = Join-Path $absOutputDir "windows-benchmark-$timestamp.csv"
$summaryPath = Join-Path $absOutputDir "windows-benchmark-$timestamp-summary.txt"

$results | ConvertTo-Json -Depth 4 | Out-File -FilePath $jsonPath -Encoding utf8
$results | Export-Csv -NoTypeInformation -Path $csvPath

$failed = $results | Where-Object { -not $_.success }
$summary = @()
$summary += "Windows benchmark run: $((Get-Date).ToString("u"))"
$summary += "Repo: $repoRoot"
$summary += "Iterations: $Iterations"
$summary += "Services: $($Services -join ', ')"
$summary += "Skip build: $SkipBuild"
$summary += ""
$summary += "Output files:"
$summary += " - $jsonPath"
$summary += " - $csvPath"
$summary += ""

$grouped = $results | Group-Object scenario, service
foreach ($group in $grouped) {
  $avg = ($group.Group | Measure-Object -Property seconds -Average).Average
  $summary += "{0} [{1}] avg={2}s runs={3}" -f $group.Group[0].scenario, $group.Group[0].service, ([Math]::Round($avg, 3)), $group.Count
}

if ($failed.Count -gt 0) {
  $summary += ""
  $summary += "Failures: $($failed.Count)"
  foreach ($f in $failed) {
    $summary += " - {0}/{1} iter={2} exit={3} error={4}" -f $f.scenario, $f.service, $f.iteration, $f.exit_code, $f.error
  }
}

$summary | Out-File -FilePath $summaryPath -Encoding utf8
$summary | ForEach-Object { Write-Host $_ }

if ($failed.Count -gt 0) {
  exit 1
}

exit 0
