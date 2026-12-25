<#
.SYNOPSIS
Check the project with one command: quickly after each piece of work, or in full. Deletes and moves nothing.

.DESCRIPTION
Without -Full, in order: the Godot version, gdformat and gdlint (gdtoolkit;
skipped with a warning when it is not installed) and the test suites that take
seconds ($quick below).

-Full adds the import before the tests, and runs every test suite instead of
the quick ones.

All of them run even when one fails, one line each is printed at the end, and
the exit code is 1 if any failed.

The Godot executable comes from -Godot, then the GODOT environment variable,
then `godot` on PATH, as in tools/run_tests.py. Logs go to .godot/check-logs/.
The import is Godot's own: it refreshes .godot/ and may write the .import and
.uid files of new assets. Any change it makes that Git sees is shown.

A new asset or a new class_name is known to the tests only after an import, so
use -Full when one was added. The import does not catch a script that fails to
parse; the suites that load it do.

.EXAMPLE
./tools/check.ps1
.EXAMPLE
./tools/check.ps1 -Full
.EXAMPLE
./tools/check.ps1 -Godot "C:\Godot\Godot_console.exe"
#>
param(
	# Path to the Godot executable.
	[string]$Godot = "",
	# Every check and every test suite, not only the quick ones.
	[switch]$Full
)

# Kept to ASCII: Windows PowerShell 5.1 misreads UTF-8 files without a BOM.
$ErrorActionPreference = "Continue"
$project = Split-Path -Parent $PSScriptRoot
$logs = Join-Path $project ".godot/check-logs"
$results = [System.Collections.Generic.List[object]]::new()
$env:PYTHONUTF8 = "1"
# Suites of the rules and the data, a second or two each.
$quick = @("hero_motor", "hit_query", "enemy_director", "route_map", "character_rig", "game_audio", "save_folder_move")

# Run a program with its output in a log, and give back its exit code.
function Invoke-Logged([string]$Program, [string[]]$Arguments, [string]$Log) {
	Write-Host "> $Program $($Arguments -join ' ')"
	# The pipe also makes PowerShell wait for Godot's windowed executable.
	& $Program @Arguments 2>&1 | ForEach-Object { "$_" } | Out-File -FilePath $Log -Encoding utf8
	return $LASTEXITCODE
}

function Show-Tail([string]$Log, [int]$Lines = 15) {
	Get-Content -Path $Log -Tail $Lines -Encoding utf8 | ForEach-Object { Write-Host "  $_" }
	Write-Host "  full log: $Log"
}

# Run one step. Its body returns @(status, note), status being PASS, FAIL or SKIP.
function Invoke-Step([string]$Name, [scriptblock]$Body) {
	Write-Host "`n== $Name"
	$watch = [System.Diagnostics.Stopwatch]::StartNew()
	try { $status, $note = & $Body } catch { $status, $note = "FAIL", $_.Exception.Message }
	$results.Add([pscustomobject]@{ Name = $Name; Status = $status; Seconds = $watch.Elapsed.TotalSeconds; Note = $note })
}

function Find-Godot {
	foreach ($given in @($Godot, $env:GODOT)) {
		if ($given) {
			if (Test-Path -LiteralPath $given -PathType Leaf) { return (Resolve-Path -LiteralPath $given).ProviderPath }
			throw "Godot was not found at '$given' (from -Godot or the GODOT environment variable)."
		}
	}
	$command = Get-Command godot -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
	if ($command) { return $command.Source }
	throw "Godot was not found. Pass -Godot <path to the executable>, set the GODOT environment variable, or put godot on PATH."
}

function Test-Gdtoolkit([string]$Tool, [string[]]$Options) {
	if (-not (Get-Command $Tool -CommandType Application -ErrorAction SilentlyContinue)) {
		Write-Warning "$Tool is not installed, so this check was skipped. To install it: pip install `"gdtoolkit==4.*`""
		return "SKIP", "gdtoolkit is not installed"
	}
	# The top folders that hold scripts; .godot/ and other hidden ones are left out.
	$folders = @(Get-ChildItem -Path $project -Directory |
		Where-Object { -not $_.Name.StartsWith(".") -and (Get-ChildItem -Path $_.FullName -Filter *.gd -File -Recurse | Select-Object -First 1) } |
		ForEach-Object { $_.Name })
	$log = Join-Path $logs "$Tool.log"
	$code = Invoke-Logged $Tool ($Options + $folders) $log
	if ($code -eq 0) { return "PASS", "" }
	Show-Tail $log
	return "FAIL", "exit code $code"
}

# Run Python and show what it prints as it comes. The note is its last line.
function Test-Python([string[]]$Arguments) {
	Write-Host "> python $($Arguments -join ' ')"
	if (-not (Get-Command python -CommandType Application -ErrorAction SilentlyContinue)) { return "FAIL", "python is not on PATH" }
	$last = ""
	& python @Arguments 2>&1 | ForEach-Object {
		# Windows PowerShell wraps what comes from stderr, and names the wrapper for an empty line.
		$line = if ($_ -is [System.Management.Automation.ErrorRecord]) { "$($_.TargetObject)" } else { "$_" }
		Write-Host "  $line"
		if ($line.Trim()) { $last = $line }
	}
	$status = if ($LASTEXITCODE -eq 0) { "PASS" } else { "FAIL" }
	return $status, $last
}

function Test-Suites([string[]]$Suites) {
	if (-not (Test-Path "tools/run_tests.py")) { return "SKIP", "tools/run_tests.py is not in the project" }
	if (-not $script:executable) { return "SKIP", "no usable Godot" }
	return Test-Python (@("tools/run_tests.py") + $Suites + @("--godot", $script:executable))
}

$encoding = [Console]::OutputEncoding
Push-Location $project
try {
	[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
	New-Item -ItemType Directory -Force -Path $logs | Out-Null
	$script:executable = $null

	Invoke-Step "godot version" {
		$found = Find-Godot
		Write-Host "> $found --version"
		$version = "$(& $found --version 2>&1 | Select-Object -Last 1)".Trim()
		Write-Host "  $version"
		# Another minor version would rewrite the project's files as it imports.
		$features = Select-String -Path "project.godot" -Pattern 'config/features=PackedStringArray\("([\d.]+)"'
		$wanted = $features.Matches[0].Groups[1].Value
		if (-not $version.StartsWith("$wanted.")) { return "FAIL", "the project needs Godot $wanted, and this is '$version'" }
		$script:executable = $found
		return "PASS", $version
	}

	Invoke-Step "gdformat" { Test-Gdtoolkit "gdformat" @("--check") }
	Invoke-Step "gdlint" { Test-Gdtoolkit "gdlint" @() }

	if ($Full) {
		Invoke-Step "godot import" {
			if (-not $script:executable) { return "SKIP", "no usable Godot" }
			$log = Join-Path $logs "import.log"
			$before = @(git status --porcelain)
			$code = Invoke-Logged $script:executable @("--headless", "--path", ".", "--import") $log
			$changed = @(git status --porcelain | Where-Object { $_ -notin $before })
			if ($changed) {
				Write-Warning "The import changed files Git keeps:"
				$changed | ForEach-Object { Write-Host "  $_" }
			}
			# Godot exits with 0 even when a file failed to import.
			$errors = @(Select-String -Path $log -Pattern '^(\s|\x1b\[[\d;]*m)*(SCRIPT |USER )?ERROR:' -Encoding utf8)
			$warnings = @(Select-String -Path $log -Pattern '^(\s|\x1b\[[\d;]*m)*WARNING:' -Encoding utf8)
			if ($code -eq 0 -and -not $errors) { return "PASS", "$($warnings.Count) warnings in the log, $($changed.Count) files changed" }
			if ($errors) {
				$errors | Select-Object -First 15 | ForEach-Object { Write-Host "  $($_.Line)" }
				Write-Host "  full log: $log"
			}
			else { Show-Tail $log }
			return "FAIL", "exit code $code, $($errors.Count) errors in the log"
		}

		Invoke-Step "all tests" { Test-Suites @() }
	}
	else {
		Invoke-Step "quick tests" { Test-Suites $quick }
	}
}
finally {
	Pop-Location
	[Console]::OutputEncoding = $encoding
}

Write-Host "`n== Summary ($(if ($Full) { 'full' } else { 'quick; -Full runs everything' }))"
foreach ($result in $results) {
	$colour = @{ PASS = "Green"; FAIL = "Red"; SKIP = "Yellow" }[$result.Status]
	Write-Host ("{0,-4}  {1,-16} {2,7:N1}s  {3}" -f $result.Status, $result.Name, $result.Seconds, $result.Note) -ForegroundColor $colour
}
$failed = @($results | Where-Object { $_.Status -ne "PASS" -and $_.Status -ne "SKIP" })
exit $(if ($failed) { 1 } else { 0 })
