# Runs at startup as SYSTEM. Creates configured page files that Windows did not load at boot, using the
# call Windows itself uses. Data drives can fail at that early stage and still work moments later.
$ErrorActionPreference = 'Stop'

$logDirectory = Join-Path $env:ProgramData 'cx_syscli'
if (-not (Test-Path -LiteralPath $logDirectory)) { New-Item -ItemType Directory -Path $logDirectory | Out-Null }
$logPath = Join-Path $logDirectory 'page_files.log'
function Write-LogLine([string]$Text) { Add-Content -LiteralPath $logPath -Value "$(Get-Date -Format s) $Text" }

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class CxPageFileNative {
    [StructLayout(LayoutKind.Sequential)]
    public struct UnicodeString {
        public ushort Length;
        public ushort MaximumLength;
        [MarshalAs(UnmanagedType.LPWStr)] public string Buffer;
    }
    [DllImport("ntdll.dll")] public static extern int RtlAdjustPrivilege(int privilege, bool enable, bool currentThread, out bool wasEnabled);
    [DllImport("ntdll.dll")] public static extern int NtCreatePagingFile(ref UnicodeString name, ref long minimumBytes, ref long maximumBytes, uint priority);
}
'@

$createPagefilePrivilege = 15
$wasEnabled = $false
[void][CxPageFileNative]::RtlAdjustPrivilege($createPagefilePrivilege, $true, $false, [ref]$wasEnabled)

$activeNames = @(Get-CimInstance Win32_PageFileUsage | ForEach-Object { $_.Name.ToLower() })
$configuredEntries = (Get-Item 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management').GetValue('PagingFiles')

$failureCount = 0
foreach ($entry in $configuredEntries) {
    if ($entry -notmatch '^([a-zA-Z]:\\\S+)\s+(\d+)\s+(\d+)$') { Write-LogLine "skipped, not a fixed size entry: $entry"; continue }
    $filePath = $Matches[1]
    [long]$minimumBytes = [long]$Matches[2] * 1MB
    [long]$maximumBytes = [long]$Matches[3] * 1MB
    if ($activeNames -contains $filePath.ToLower()) { Write-LogLine "already active: $filePath"; continue }

    $nativePath = "\??\$filePath"
    $name = New-Object CxPageFileNative+UnicodeString
    $name.Buffer = $nativePath
    $name.Length = $nativePath.Length * 2
    $name.MaximumLength = $name.Length + 2
    $status = [CxPageFileNative]::NtCreatePagingFile([ref]$name, [ref]$minimumBytes, [ref]$maximumBytes, 0)
    if ($status -eq 0) { Write-LogLine "created: $filePath" }
    else { $failureCount++; Write-LogLine ("FAILED: {0} status 0x{1:X8}" -f $filePath, $status) }
}
if ($failureCount -gt 0) { exit 1 }
