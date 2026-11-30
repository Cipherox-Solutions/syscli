# Sets up the tools in tools.config.json: clones each tool's repo into the workspace, then runs tools/<name>.ps1 if it has one.
# Answers from `setup` are saved in .local/tools.json, so re-running asks with your last answers as defaults.
param(
    [ValidateSet('list', 'setup', 'install')][string]$Action = 'list',
    [string]$Only = '',
    [switch]$Yes,
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot -Parent) 'tools.config.json'),
    [string]$AnswersPath = (Join-Path (Split-Path $PSScriptRoot -Parent) '.local\tools.json')
)

. (Join-Path $PSScriptRoot '..\windows_config\lib\common.ps1')

function Install-GitRepository([string]$Url, [string]$Directory, [string]$Branch) {
    if (Test-Path -LiteralPath (Join-Path $Directory '.git')) {
        $currentUrl = git -C $Directory remote get-url origin
        if ($currentUrl -ne $Url) { throw "$Directory is a clone of $currentUrl, not $Url" }
        return
    }
    if ((Test-Path -LiteralPath $Directory) -and (Get-ChildItem -LiteralPath $Directory -Force | Select-Object -First 1)) {
        throw "$Directory exists and is not an empty folder or a clone of $Url"
    }
    Write-Change "clone $Url to $Directory"
    if ($Branch) { git clone --branch $Branch $Url $Directory } else { git clone $Url $Directory }
    if ($LASTEXITCODE -ne 0) { throw "git clone $Url failed with exit code $LASTEXITCODE" }
}

$config = Read-JsonFile $ConfigPath
$toolNames = @($config.tools.PSObject.Properties.Name)
$answers = if (Test-Path -LiteralPath $AnswersPath) { Read-JsonFile $AnswersPath } else { [pscustomobject]@{ workspace = $config.workspace; tools = [pscustomobject]@{} } }
$workspace = $answers.workspace

function Get-ToolDefault([string]$Name) {
    $saved = $answers.tools.$Name
    if ($null -ne $saved) { return [bool]$saved }
    return [bool]$config.tools.$Name.default
}

if ($Action -eq 'list') {
    Write-Host "workspace: $workspace"
    foreach ($name in $toolNames) {
        $state = if (Get-ToolDefault $name) { 'yes' } else { 'no ' }
        Write-Host "$state $name  $($config.tools.$name.question)"
    }
    exit 0
}

$selectedNames = @($Only -split ',' | Where-Object { $_ })
foreach ($name in $selectedNames) {
    if ($toolNames -notcontains $name) { throw "Unknown tool '$name'. Run: syscli tools list" }
}

$chosenNames = New-Object System.Collections.ArrayList
if ($selectedNames.Count -gt 0) { [void]$chosenNames.AddRange($selectedNames) }
else {
    if ($Action -eq 'setup' -and -not $Yes) {
        $typedWorkspace = Read-Host "Directory for your projects [$workspace]"
        if ($typedWorkspace) { $workspace = $typedWorkspace }
    }
    $savedAnswers = [ordered]@{}
    foreach ($name in $toolNames) {
        $wantsTool = Get-ToolDefault $name
        if ($Action -eq 'setup' -and -not $Yes) {
            $defaultText = if ($wantsTool) { 'y' } else { 'n' }
            $typed = Read-Host "$($config.tools.$name.question) (y/n) [$defaultText]"
            if ($typed) { $wantsTool = ($typed -eq 'y') }
        }
        $savedAnswers[$name] = $wantsTool
        if ($wantsTool) { [void]$chosenNames.Add($name) }
    }
    $answersDirectory = Split-Path $AnswersPath -Parent
    if (-not (Test-Path -LiteralPath $answersDirectory)) { New-Item -ItemType Directory -Path $answersDirectory | Out-Null }
    ConvertTo-Json -InputObject @{ workspace = $workspace; tools = $savedAnswers } | Set-Content -LiteralPath $AnswersPath -Encoding UTF8
}

# Config order is install order, so a tool's requirements come first.
$installNames = New-Object System.Collections.ArrayList
foreach ($name in $chosenNames) {
    foreach ($required in @($config.tools.$name.requires)) {
        if ($required -and $chosenNames -notcontains $required -and $installNames -notcontains $required) {
            Write-Note "$name needs $required, adding it"
            [void]$installNames.Add($required)
        }
    }
    if ($installNames -notcontains $name) { [void]$installNames.Add($name) }
}
$orderedNames = @($toolNames | Where-Object { $installNames -contains $_ })

$failedTools = @()
foreach ($name in $orderedNames) {
    Write-Host $name -ForegroundColor Cyan
    $settings = $config.tools.$name
    $directory = if ($settings.directory) { Join-Path $workspace $settings.directory } else { '' }
    $scriptPath = Join-Path $PSScriptRoot "tools\$name.ps1"
    try {
        if ($settings.repo) { Install-GitRepository $settings.repo $directory $settings.branch }
        if (Test-Path -LiteralPath $scriptPath) { & $scriptPath -Settings $settings -Workspace $workspace -Directory $directory }
    }
    catch {
        $failedTools += $name
        Write-Host "  [failed] $($_.Exception.Message)" -ForegroundColor Red
    }
}

Write-Host ''
Write-Host "$($CxRunState.PendingChangeCount) changes made."
if ($failedTools.Count -gt 0) {
    Write-Host "Failed tools: $($failedTools -join ', ')" -ForegroundColor Red
    exit 1
}
exit 0
