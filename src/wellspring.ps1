<#
.SYNOPSIS
    Assesses Windows ACLs for explicit permissions

.PARAMETER Version
    -Version or -V. Passed with no other arguments, returns the Wellspring version.

.PARAMETER TargetPath
    Required. Positional (0). A valid path to the directory or file to assess.

.PARAMETER ReportPath
    Required. Positional (1). A valid path to the directory to write the report file to.

.PARAMETER Clean
    Optional. -Clean or -C. Cleans up the icacls /save report file. Saves considerable disk space if the icacls report is not needed.

.PARAMETER Single
    Optional. -Single or -S. When passed with a directory TargetPath, runs against the directory non-recursively (recursive is default behavior). If TargetPath is to a file, this flag is implicit.

.PARAMETER Quiet
    Optional. -Quiet or -Q. Suppresses all progress logging, keeps terminal silent throughout run excepting errors.
#>

#Requires -Version 5.1

# --------
# NOTES
# --------

# NOTE: file outputs are UTF-8 encoded to ensure they read correctly in File Explorer's preview pane
# NOTE: ACL permission and header acronyms can be defined here: https://learn.microsoft.com/en-us/windows/win32/secauthz/ace-strings or here: https://uwconnect.uw.edu/it?id=kb_article_view&sysparm_article=KB0034194

# --------
# CODE ANALYSIS CONFIG
# --------

# suppress faulty dev warnings
[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseDeclaredVarsMoreThanAssignments", "has_started", Justification = "Variable used in below process block")]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseDeclaredVarsMoreThanAssignments", "current_group", Justification = "Variable used in below process block")]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute("PSUseDeclaredVarsMoreThanAssignments", "sid_given_names", Justification = "Variable used in below process block")]

# --------
# PARAMETERS
# --------

[CmdletBinding(DefaultParameterSetName="TrueCall")]
param (
        # reply with version
        [Parameter(Mandatory=$true, ParameterSetName = "Version")]
        [Alias("V")]
        [switch]$Version,

        # require params and validate that directory paths actually exists
        [Parameter(Mandatory=$true, Position = 0, ParameterSetName = "TrueCall")]
        [ValidateScript({Test-Path ($_ -replace '\"', "")})]
        [string]$TargetPath, # topmost folder to recursively get ACLs of
        [Parameter(Mandatory=$true, Position = 1, ParameterSetName = "TrueCall")]
        [ValidateScript({Test-Path ($_ -replace '\"', "") -PathType Container})]
        [string]$ReportPath, # folder to deposit reports in

        [Parameter(ParameterSetName = "TrueCall")]
        [Alias("C")]
        [switch]$Clean, # do not preserve icacls restore report if true
        [Parameter(ParameterSetName = "TrueCall")]
        [Alias("S")]
        [switch]$Single, # target single item non-recursively if true
        [Parameter(ParameterSetName = "TrueCall")]
        [Alias("Q")]
        [switch]$Quiet # silences standard output if true
)

# --------
# VERSION
# --------

# report version, if requested
if ($PSCmdlet.ParameterSetName -eq "Version") {
    $current_version = "v1.0.0"
    $current_release_date = "2026-11-11"
    Write-Host "Current Wellspring version:`r`n$current_version - Released $current_release_date"
    exit
}

# --------
# QUIET FLAG HANDLING
# --------

if ($Quiet) {
    # for script scope, send write-host to empty function (silence it)
    function Write-Host {}
}

# --------
# SETUP
# --------

# resolve input paths
$test_path_full = "\\?\$((Convert-Path -Path ($TargetPath -replace '\"', '')) -replace '(.*)\\$', '$1' -replace ':$', ':\')"
$report_folder_full = "\\?\$((Convert-Path -Path ($ReportPath -replace '\"', '')) -replace '(.*)\\$', '$1' -replace ':$', ':\')"
$target_is_file = Test-Path $test_path_full -PathType Leaf

# resolve output paths
$current_timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$current_timestamp_filename = Get-Date $current_timestamp -Format "yyyyMMdd_HHmmss"
$raw_save_file = $report_folder_full + "\backup_ACLs_${current_timestamp_filename}_raw.txt"
$interpreted_save_file = $raw_save_file -replace "raw", "explicit-only"

# define common regex patterns
$test_leaf = Split-Path -Path $test_path_full -Leaf
$test_leaf_pattern = [regex]::Escape($test_leaf)

# create tracking objects
$total_path_count = 0
$processed_path_count = 0
$result_path_count = 0
$result_object_count = 0
$unique_object_count = 0
$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

# --------
# icacls Report
# --------

# read raw perms and write restorable save file
Write-Host "  Indexing all ACLs. Sit tight, this may take a sec..."

# run recursively unless flagged for single file only
if ($Single -or $target_is_file) {
    icacls $test_path_full /save $raw_save_file /C | ForEach-Object { $total_path_count++ }
} else {
    icacls $test_path_full /save $raw_save_file /T /C | ForEach-Object { $total_path_count++ }
}
$total_path_count-- # correct for summary output from icacls
if ($total_path_count -eq 0) {
    Write-Error "ERROR: icacls processed 0 paths, this should not happen"
    exit
}

Write-Host "`r  Elapsed Time: $($stopwatch.Elapsed.ToString("hh\:mm\:ss\.ff")) | $total_path_count Paths Scanned" -ForegroundColor Green

# --------
# Explicit-Only Report
# --------

Write-Host "  Isolating explicit permissions..."

# create filtered explicit-perm only reference
"This report isolates all explicit ACL perms at or under the root path." +
"`r`n(For human reference and audit use, not for command line ACL restoration)" +
"`r`n`r`n----------------`r`n" +
"`r`nRoot Path:  $($test_path_full -replace '\\\\\?\\', '')" +
"`r`nGenerated:  $current_timestamp" +
"`r`n`r`n----------------" |
Set-Content -LiteralPath $interpreted_save_file -Encoding utf8

# label each object type and group by path
Get-Content -LiteralPath $raw_save_file -Encoding unicode |
# label and split lines (note that SACLs are split later, near the end)
# TODO: 2026-11-13 twood | Object header check can surely be optimized better, currently fairly expensive to address a rare edge case
ForEach-Object {
    $_ -replace
        '(^[a-zA-Z]+:[a-zA-Z]*)\(', ("DACL Header:  " + '$1' + "`r`nObject:       (") -replace
        '(?<=Object:       .*)\)\(', ")`r`nObject:       (" -split
        "`r`n"  -replace
        $test_leaf_pattern, "Path:         $test_leaf_pattern"
} |
Select-String -Pattern 'Object:       \(A;.*ID.*;' -NotMatch | # minor speedup by removing known non-matches
# isolate paths carrying objects with explicit permissions
ForEach-Object -Begin {
    # explicit permission grouping variables
    $has_started = $false
    $current_group = New-Object System.Collections.Generic.List[string]
} -Process {
    # reset group loop when path line found
    if ($_ -like "Path:*") {
        # after first loop, always reset on path, but only flush to pipe if an object had explicit permissions
        if ($has_started) {
            if ($current_group.Count -gt 2) {
                $current_group.ToArray()
                $result_path_count++
                # update status timer
                # Write-Host -NoNewLine "`rElapsed Time: $($stopwatch.Elapsed.ToString("hh\:mm\:ss\.ff")) | $result_path_count Paths Affected Out Of $processed_path_count Paths Checked"
            }
            $current_group.Clear()
        # first path shouldn't trigger flush
        } else {
            $has_started = $true
        }
        $current_group.Add(("`r`n" + $_))
        $processed_path_count++
    # process header normally
    } elseif ($_ -like "DACL Header:*") {
        $current_group.Add($_)
    # if line is of type object and has an explicit perm, flag a hit
    } elseif ($_ -like "Object:*") {
        $current_group.Add($_)
        $result_object_count++
    }

    # Write-Host "$processed_path_count | $_"
    # update progress note semi-regularly
    if ($processed_path_count % 5000 -eq 0) {
        Write-Host -NoNewLine "`r  Elapsed Time: $($stopwatch.Elapsed.ToString("hh\:mm\:ss\.ff")) | $result_path_count Affected Paths Found | $processed_path_count/$total_path_count Paths Processed | $(($processed_path_count / $total_path_count).ToString("P")) Done |" -ForegroundColor Green
        # Write-Host -NoNewline "`r$processed_path_count" -ForegroundColor Green
    }
} -End {
    # flush last path
    if ($current_group.Count -gt 2) {
        $current_group.ToArray()
        $result_path_count++
    }
    $current_group.Clear()
} |
ForEach-Object -Begin {
    # cache table for security lookups
    $sid_given_names = @{}
} -Process {
    # pass paths and headers through
    if ($_ -notlike "Object:*") {
        $_
    } else {
        $sid = $_ -replace '.*;(.*)\).*', '$1'
        # read cache
        if ($sid_given_names.ContainsKey($sid)) {
            $object_name = $sid_given_names[$sid]
        # write cache
        } else {
            try {
                $object_name = (New-Object System.Security.Principal.SecurityIdentifier($sid)).Translate([System.Security.Principal.NTAccount]).Value
            } catch [System.Security.Principal.IdentityNotMappedException] {
                $object_name = "OBJECT DELETED"
            } catch {
                $object_name = "UNTRANSLATEABLE UNKNOWN: $sid"
            }
            $sid_given_names[$sid] = $object_name
        }
        # append given name in front of permission object, and ensure any empty SACLs are on their own line
        $_ -replace
            "\(", ($object_name + " | (") -replace
            '\)(.+)', (")`r`nSACL Header:  " + '$1')
    }
} -End {
    $script:unique_object_count = $sid_given_names.Count
} |
Add-Content -LiteralPath $interpreted_save_file -Encoding utf8

$percent_paths_affected = ($result_path_count / $processed_path_count).ToString("P")
$average_explicit_targets = 0
try {
    $average_explicit_targets = ($result_object_count / $result_path_count).ToString("0.00")
} catch {
    $average_explicit_targets = "0.00"
}
Write-Host -NoNewLine "`r  Elapsed Time: $($stopwatch.Elapsed.ToString("hh\:mm\:ss\.ff")) | $result_path_count Affected Paths Found | $processed_path_count/$total_path_count Paths Processed | $(($processed_path_count / $total_path_count).ToString("P")) Done |`r`n" -ForegroundColor Green
"`r`n----------------`r`n" +
"`r`nTotal Paths Checked:              $processed_path_count" +
"`r`nTotal Paths Affected:             $result_path_count" +
"`r`nTotal Explicit Security Targets:  $result_object_count" +
"`r`nUnique Explicit Targets:          $unique_object_count" +
"`r`nAverage Explicit Targets/Path:    $average_explicit_targets" +
"`r`nPercent of Paths Affected:        $percent_paths_affected" |
Add-Content -LiteralPath $interpreted_save_file -Encoding utf8

# stop watch and log output
$stopwatch.Stop()
$total_seconds = $stopwatch.Elapsed.TotalSeconds
"`r`nExecution Time (Seconds):         $total_seconds" +
"`r`nAvg. Time Per Path (Seconds):     $([Math]::Round($total_seconds / $processed_path_count, 6))" |
Add-Content -LiteralPath $interpreted_save_file -Encoding utf8

# --------
# Wrap-up
# --------

# remove icacls restore file if flagged
if ($Clean) {
    Remove-Item -Path $raw_save_file
}

# Report final locations
Write-Host "  Execution Time (Seconds):   $total_seconds"
Write-Host "  icacls Restore File:        `"$($raw_save_file -replace '\\\\\?\\', '')`"" + `
"`r`n  Explicit Permissions List:  `"$($interpreted_save_file -replace '\\\\\?\\', '')`""
