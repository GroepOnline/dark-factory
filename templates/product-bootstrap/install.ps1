# Install product bootstrap into a real app
param(
  [Parameter(Mandatory = $true)]
  [string]$TargetRepo,
  [switch]$WithDesignSkills,
  [switch]$WithAntiSlop
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath $TargetRepo)) { throw "TargetRepo not found: $TargetRepo" }

function Resolve-FinalPath([string]$Path, [int]$Depth = 0) {
  if ($Depth -gt 64) { throw "Too many directory links while resolving $Path" }
  $full = [IO.Path]::GetFullPath($Path)
  $parent = [IO.Path]::GetDirectoryName($full)
  if ($parent) {
    $canonicalParent = Resolve-FinalPath -Path $parent -Depth ($Depth + 1)
    $leaf = [IO.Path]::GetFileName($full)
    $full = Join-Path $canonicalParent $leaf
  }
  $item = Get-Item -LiteralPath $full -Force
  $linkTarget = $null
  if ($item.PSObject.Properties["LinkTarget"] -and $item.LinkTarget) { $linkTarget = $item.LinkTarget }
  elseif ($item.PSObject.Properties["Target"] -and $item.Target) { $linkTarget = @($item.Target)[0] }
  if (-not $linkTarget) { return $full }
  if ($linkTarget -match '^Volume\{[0-9a-fA-F-]+\}\\?$') { $linkTarget = '\\?\' + $linkTarget }
  if (-not [IO.Path]::IsPathRooted($linkTarget)) { $linkTarget = Join-Path (Split-Path -LiteralPath $full) $linkTarget }
  return Resolve-FinalPath -Path $linkTarget -Depth ($Depth + 1)
}

$TargetRepo = Resolve-FinalPath (Resolve-Path -LiteralPath $TargetRepo).ProviderPath
$installerRepoRoot = Resolve-FinalPath (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..\..")).ProviderPath
if ($TargetRepo -ieq $installerRepoRoot) { throw "Refusing to install inside the repository that contains the installer: $TargetRepo" }

$destCursor = Join-Path $TargetRepo ".cursor"
$destDevin = Join-Path $TargetRepo ".devin"
$destRoot = $TargetRepo
New-Item -ItemType Directory -Force -Path $destCursor | Out-Null
New-Item -ItemType Directory -Force -Path $destDevin | Out-Null

Copy-Item -Force -LiteralPath (Join-Path $PSScriptRoot "BUGBOT.md") -Destination (Join-Path $destRoot "BUGBOT.md")
Copy-Item -Force -LiteralPath (Join-Path $PSScriptRoot "dune.md") -Destination (Join-Path $destCursor "dune.md")
Copy-Item -Force -LiteralPath (Join-Path $PSScriptRoot "cursor-settings.json") -Destination (Join-Path $destCursor "settings.json")
$gitName = (git config --global user.name)
$gitEmail = (git config --global user.email)

function ConvertTo-ShSingleQuoted([string]$Value) {
  $singleQuote = [string][char]39
  $escapedQuote = $singleQuote + "\" + $singleQuote + $singleQuote
  return $singleQuote + ($Value -replace "'", $escapedQuote) + $singleQuote
}

$blueprint = Get-Content -LiteralPath (Join-Path $PSScriptRoot "devin-blueprint.yaml") -Raw -Encoding UTF8
if ($gitName -and $gitEmail) {
  $shellName = ConvertTo-ShSingleQuoted $gitName
  $shellEmail = ConvertTo-ShSingleQuoted $gitEmail
  $blueprint = $blueprint.Replace('{{GIT_NAME}}', $shellName).Replace('{{GIT_EMAIL}}', $shellEmail)
} else {
  $blueprint = $blueprint -replace '(?m)^  git config user\.name \{\{GIT_NAME\}\}\r?\n', '' -replace '(?m)^  git config user\.email \{\{GIT_EMAIL\}\}\r?\n', ''
  Write-Host "WARN: git user.name/user.email not set globally; cloud sessions will use the default commit identity. Set them or edit .devin/blueprint.yaml."
}
[IO.File]::WriteAllText((Join-Path $destDevin "blueprint.yaml"), $blueprint)
Copy-Item -Force -LiteralPath (Join-Path $PSScriptRoot "devin-config.json") -Destination (Join-Path $destDevin "config.json")

$rulesDir = Join-Path $destCursor "rules"
New-Item -ItemType Directory -Force -Path $rulesDir | Out-Null
Copy-Item -Force -LiteralPath (Join-Path $PSScriptRoot "anti-ai-ui.mdc") -Destination (Join-Path $rulesDir "anti-ai-ui.mdc")

$scriptsDir = Join-Path $destRoot "scripts"
New-Item -ItemType Directory -Force -Path $scriptsDir | Out-Null
$gatesDir = Join-Path $PSScriptRoot "gates"
if (-not (Test-Path -LiteralPath $gatesDir)) { throw "Gate pack missing: $gatesDir" }
Get-ChildItem -LiteralPath $gatesDir -Filter "*.mjs" | ForEach-Object {
  Copy-Item -Force -LiteralPath $_.FullName -Destination (Join-Path $scriptsDir $_.Name)
}

$pkg = Join-Path $destRoot "package.json"
$wire = Join-Path $PSScriptRoot "wire-package-scripts.mjs"
if ((Test-Path -LiteralPath $pkg) -and (Test-Path -LiteralPath $wire)) {
  & node $wire $pkg
  if ($LASTEXITCODE -ne 0) { throw "wire-package-scripts.mjs failed ($LASTEXITCODE)" }
}

$agentsSrc = Join-Path $PSScriptRoot "AGENTS.product.md"
$privateSrc = Join-Path $PSScriptRoot "PRIVATE.product.md"
$claudeSrc = Join-Path $PSScriptRoot "CLAUDE.product.md"
if (Test-Path -LiteralPath $agentsSrc) {
  $name = Split-Path $TargetRepo -Leaf
  [IO.File]::WriteAllText((Join-Path $destRoot "AGENTS.md"), ((Get-Content -LiteralPath $agentsSrc -Raw -Encoding UTF8).Replace('{{PRODUCT}}', $name)))
  [IO.File]::WriteAllText((Join-Path $destRoot "PRIVATE.md"), ((Get-Content -LiteralPath $privateSrc -Raw -Encoding UTF8).Replace('{{PRODUCT}}', $name)))
  if (Test-Path -LiteralPath $claudeSrc) {
    [IO.File]::WriteAllText((Join-Path $destRoot "CLAUDE.md"), ((Get-Content -LiteralPath $claudeSrc -Raw -Encoding UTF8).Replace('{{PRODUCT}}', $name)))
  }
}

$auditDir = Join-Path $destRoot "audit"
$docsDir = Join-Path $destRoot "docs"
$wfDir = Join-Path $destRoot ".github\workflows"
New-Item -ItemType Directory -Force $auditDir, $docsDir, $wfDir | Out-Null
$auditLedger = Join-Path $auditDir "smells.tsv"
if (-not (Test-Path -LiteralPath $auditLedger)) {
  [System.IO.File]::Copy((Join-Path $PSScriptRoot "audit\smells.tsv"), $auditLedger, $false)
}
Copy-Item -Force -LiteralPath (Join-Path $PSScriptRoot "SELF-IMPROVE.product.md") -Destination (Join-Path $docsDir "SELF-IMPROVE.md")
Copy-Item -Force -LiteralPath (Join-Path $PSScriptRoot "factory-gate.product.yml") -Destination (Join-Path $wfDir "factory-gate.yml")

Write-Host "Copied BUGBOT.md, .cursor/dune.md, .cursor/settings.json, .cursor/rules/anti-ai-ui.mdc, gates/*.mjs -> scripts/, .devin/blueprint.yaml, .devin/config.json, AGENTS.md, CLAUDE.md, PRIVATE.md, audit/smells.tsv, docs/SELF-IMPROVE.md, .github/workflows/factory-gate.yml"
Write-Host "Wired package.json gate scripts when package.json exists. No visual-parity (needs baselines)."

Push-Location -LiteralPath $TargetRepo
try {
  if ($WithDesignSkills) {
    npx --yes skills add poteto/noodle --skill frontend-design
    npx --yes skills add poteto/noodle --skill make-interfaces-feel-better
    npx --yes skills add poteto/noodle --skill interaction-design
  }
  if ($WithAntiSlop) {
    npx --yes skills add dmmulroy/anti-slop --skill install-anti-slop
  }
}
finally {
  Pop-Location
}

Write-Host @"

Next in a Cursor chat opened on ${TargetRepo}:
  /create-verification-skill
  schedule daily /maintain-verification-skill
  pin /poteto-mode as Custom Mode (Opt+Enter)

Do not arm Autopilot until control-* --help works and CI fails a deliberate illegal import.
"@
