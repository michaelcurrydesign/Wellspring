<#
.SYNOPSIS
    Assesses Windows ACLs for explicit permissions

.PARAMETER Version
    -Version or -V. Passed with no other arguments, returns the Wellspring version.

.PARAMETER TargetPath
    Required. String. Positional (0). A valid path to the directory or file to assess.

.PARAMETER ReportPath
    Required. String. Positional (1). A valid path to the directory to write the report file to.

.PARAMETER ErrorLoggingMode
    Optional. Int. -ErrorLoggingMode or -E. There are three options for how to handle path access errors
        1 (Default): Log in report file.
        2: Log to stderr.
        3: Silence completely.

.PARAMETER Clean
    Optional. Switch. -Clean or -C. Cleans up the icacls /save report file. Saves considerable disk space if the icacls report is not needed.

.PARAMETER OnlyFiles
    Optional. Switch. -OnlyFiles or -F. Restricts final report to only paths to files. Does nothing if TargetPath is to a file or -Single is set.

.PARAMETER OnlyDirectories
    Optional. Switch. -OnlyDirectories or -D. Restricts final report to only paths to directories. Does nothing if TargetPath is to a file or -Single is set.

.PARAMETER Single
    Optional. Switch. -Single or -S. When passed with a directory TargetPath, runs against the directory non-recursively (recursive is default behavior). If TargetPath is to a file, this flag is implicit.

.PARAMETER Quiet
    Optional. Switch. -Quiet or -Q. Suppresses all progress logging, keeps terminal silent throughout run excepting errors.

.NOTES
    Author:        Thalia Wood (twood-mcd (work), or polygeist111 (personal))
    Version:       1.1.1
    Release Date:  2026-11-20

.LINK
    https://github.com/twood-mcd/Wellspring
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

[CmdletBinding(PositionalBinding = $false, DefaultParameterSetName = "TrueCall")]
param (
        # reply with version
        [Parameter(Mandatory = $true, ParameterSetName = "Version")]
        [Alias("V")]
        [switch]$Version,

        # require params and validate that directory paths actually exists
        [Parameter(Mandatory = $true, Position = 0, ParameterSetName = "TrueCall")]
        [ValidateScript({Test-Path ($_ -replace '\"', "")})]
        [string]$TargetPath, # topmost folder to recursively get ACLs of
        [Parameter(Mandatory = $true, Position = 1, ParameterSetName = "TrueCall")]
        [ValidateScript({Test-Path ($_ -replace '\"', "") -PathType Container})]
        [string]$ReportPath, # folder to deposit reports in

        [Parameter(ParameterSetName = "TrueCall")]
        [ValidateSet(1, 2, 3)]
        [Alias("E")]
        [int]$ErrorLoggingMode = 1, # 1 (default): Log in report file  2: Log to stderr  3: Silence completely. 3 is most performant

        [Parameter(ParameterSetName = "TrueCall")]
        [Alias("C")]
        [switch]$Clean, # do not preserve icacls restore report if true
        [Parameter(ParameterSetName = "TrueCall")]
        [Alias("F")]
        [switch]$OnlyFiles, # limits wellspring report to files
        [Parameter(ParameterSetName = "TrueCall")]
        [Alias("D")]
        [switch]$OnlyDirectories, # limits wellspring report to directories
        [Parameter(ParameterSetName = "TrueCall")]
        [Alias("S")]
        [switch]$Single, # target single item non-recursively if true
        [Parameter(ParameterSetName = "TrueCall")]
        [Alias("Q")]
        [switch]$Quiet # silences standard output if true
)

# --------
# SOURCES
# --------

. "$PSScriptRoot\lib\format-errors.ps1"

# --------
# VERSION CALL
# --------

# report version, if requested
if ($PSCmdlet.ParameterSetName -eq "Version") {
    $current_version = "v1.1.1"
    $current_release_date = "2026-11-20"
    Write-Host "Current Wellspring version:`r`n$current_version - Released $current_release_date"
    exit
}

# --------
# SETUP
# --------

# resolve input paths
$target_path_full = "\\?\$((Convert-Path -Path $TargetPath) -replace '(.*)\\$', '$1')" -replace '\\\\\?\\(.*):$', '$1:\'
$report_folder_full = "\\?\$((Convert-Path -Path $ReportPath) -replace '(.*)\\$', '$1')" -replace '\\\\\?\\(.*):$', '$1:\'

# resolve output paths
$current_timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$current_timestamp_filename = Get-Date $current_timestamp -Format "yyyyMMdd_HHmmss"
$raw_save_file = $report_folder_full + "\backup_ACLs_${current_timestamp_filename}_raw.txt"
$interpreted_save_file = $raw_save_file -replace "raw", "explicit-only"
$error_log_file = $raw_save_file -replace "raw", "errors-temp" # this file is consumed and deleted by the end
$error_path = $error_log_file # this determines error logging direction

# define target components
$target_parent = (Split-Path -Path $target_path_full -Parent) -replace '\\\\\?\\', ""  # this is the part of the path that icacls excludes from its report, annoyingly
if ($target_parent -eq "") { $target_parent = $target_path_full -replace '\\$', "" } # handle drive letter without parent

# tracking objects
$total_path_count = 0
$processed_path_count = 0
$result_path_count = 0
$result_object_count = 0
$unique_object_count = 0
$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

# buffers & caches
$sid_given_names = @{} # sid translation cache
$report_write_buffer = [System.Collections.Generic.List[string]]::new()

# state vars
$target_is_file = Test-Path $target_path_full -PathType Leaf # flag for implicit -S call

# --------
# FLAG PRE-HANDLING
# --------

if ($OnlyFiles -and $OnlyDirectories) {
    Write-Error "ERROR: Bad arguments. OnlyFiles and OnlyDirectories cannot both be true."
    exit
}

if ($Quiet) { # for script scope, send write-host to empty function (silence it)
    function Write-Host {}
}

if ($Single -or $target_is_file) { # Only-x flags are meaningless on single runs of all kinds
    $OnlyFiles = $false
    $OnlyDirectories = $false
}

if ($ErrorLoggingMode -eq 1) { New-Item $error_log_file -ItemType File | Out-Null } # icacls redirect gets mad if file doesn't already exist

$active_flags = ("ErrorLoggingMode: $ErrorLoggingMode, " + # build flag string. note that Quiet (and any future flags that do not affect report output) are not included
    "$(if ($Clean) { "Clean," }) " +
    "$(if ($OnlyFiles) { "OnlyFiles," }) " +
    "$(if ($OnlyDirectories) { "OnlyDirectories," }) " +
    "$(if ($Single) { "Single," })") -replace
        '[ ,]*$', "" -replace
        '\s{2,}', " "

# --------
# ICACLS REPORT
# --------

# read raw perms and write restorable save file
Write-Host "  Indexing all ACLs. Sit tight, this may take a sec..."

# run recursively unless flagged for single file only
$icacls_args = [System.Collections.Generic.List[string]]@(
    $target_path_full
    "/save"
    $raw_save_file
    "/C"
)
if (-not ($Single -or $target_is_file)) { $icacls_args.Add("/T") }
if ($Quiet) { $icacls_args.Add("/Q") } else { $total_path_count-- } # no need to count total paths at this step if not logging to console, offers 20% speedup. If not quiet, decrement by 1 to offset summary line
switch ($ErrorLoggingMode) {
    1 { icacls @icacls_args 2>>$error_path | ForEach-Object { $total_path_count++ } }
    2 { icacls @icacls_args | ForEach-Object { $total_path_count++ } }
    3 { icacls @icacls_args 2>$null | ForEach-Object { $total_path_count++ } }
}
if (-not $Quiet -and $total_path_count -eq 0) { # NOTE: 2026-11-19 twood | inefficient non-nested if is acknowledged, but it reads easier and is near-zero impact
    Write-Error "ERROR: icacls processed 0 paths, this should not happen"
    exit
}

Write-Host "`r  Elapsed Time: $($stopwatch.Elapsed.ToString("hh\:mm\:ss\.ff")) | $total_path_count Paths Scanned" -ForegroundColor Green

# --------
# REPORT HEADER
# --------

Write-Host "  Isolating explicit permissions..."

# create filtered explicit-perm only reference
"This report isolates all explicit ACL perms at or under the root path." +
    "`r`n(For human reference and audit use, not for command line ACL restoration)" +
    "`r`n`r`n----------------`r`n" +
    "`r`nRoot Path:     $($target_path_full -replace '\\\\\?\\', '')" +
    "`r`nGenerated:     $current_timestamp" +
    "`r`nActive Flags:  $active_flags" +
    "`r`n`r`n----------------" |
    Set-Content -LiteralPath $interpreted_save_file -Encoding utf8

# --------
# REPORT BODY
# --------

Get-Content -LiteralPath $raw_save_file -Encoding unicode -ReadCount 2 |
    & { process { # parse all objects to only target objects and relevant labelled lines
        $script:processed_path_count++

        $path_obj = $_
        $path_obj[1] = $path_obj[1] -replace '\(', "`r`nObject:       ("

        if ($path_obj[1] -match '\(A;(?:(?!ID)[^;])*;') { # find objects without ID in inheritance
            $path_string = "$target_parent\$($path_obj[0])" -replace '\\$', ""
            if ($OnlyFiles -or $OnlyDirectories) { # apply flag filters at very top of pipe when path details are grouped
                $is_leaf = Test-Path $path_string -PathType Leaf
                if ($OnlyFiles -and -not $is_leaf) { return }
                if ($OnlyDirectories -and $is_leaf) { return }
            }
            $script:result_path_count++
            # unpack each item onto its own row and label accordingly
            "`r`nPath:         $path_string`r`nDACL Header:  $($path_obj[1])" -replace
                '\r\nObject:       \(A;.*ID.*\)', "" -replace
                '(S:[a-zA-Z_]*)(?:$|\()', ("`r`nSACL Header:  " + '$1') -split
                "`r`n"
            return
        }
    }} |
    & { process { #translate object SIDs to names
        if ($_ -notlike "Object:*") { # pass non-objects through
            $_
            return
        }

        $script:result_object_count++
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
        # append given name in front of permission object
        $_ -replace "\(", ($object_name + " | (")
        return
    }} |
    & { process { # batches add-contents to once per path, instead of every line. Writes report body
        # NOTE: Batching has a negligible performance benefit on small datasets, but saves considerable time on large sets
        if ([string]::IsNullOrEmpty($_)) {
            if ($script:processed_path_count % 5000 -eq 0) { # update progress note semi-regularly
                Write-Host -NoNewLine "`r  Elapsed Time: $($script:stopwatch.Elapsed.ToString("hh\:mm\:ss\.ff")) | $script:result_path_count Affected Paths Found | $script:processed_path_count/$script:total_path_count Paths Processed | $(($script:processed_path_count / $script:total_path_count).ToString("P")) Done |" -ForegroundColor Green
            }
            $report_write_buffer.Add($_)
            Add-Content -LiteralPath $interpreted_save_file -Encoding utf8 -Value $report_write_buffer
            $report_write_buffer.Clear()
            return
        }

        $report_write_buffer.Add($_)
    }}
    Add-Content -LiteralPath $interpreted_save_file -Encoding utf8 -Value $report_write_buffer # flush final buffer

# --------
# REPORT FOOTER
# --------

if ($result_path_count -eq 0) {
    "  No explicit permissions ^_^" |
    Add-Content -LiteralPath $interpreted_save_file -Encoding utf8
}

$unique_object_count = $sid_given_names.Count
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

if ($ErrorLoggingMode -eq 1) { Format-Errors $error_log_file $interpreted_save_file }

# stop watch and log output
$stopwatch.Stop()
$total_seconds = $stopwatch.Elapsed.TotalSeconds
"`r`nExecution Time (Seconds):         $(($total_seconds).ToString("F6"))" +
    "`r`nAvg. Time Per Path (Seconds):     $(($total_seconds / $processed_path_count).ToString("F6"))" |
    Add-Content -LiteralPath $interpreted_save_file -Encoding utf8

# --------
# WRAP-UP
# --------

# remove icacls restore file if flagged
if ($Clean) {
    Remove-Item -Path $raw_save_file
}

# Report final locations
Write-Host "  Execution Time (Seconds):   $total_seconds"
Write-Host "  icacls Restore File:        `"$($raw_save_file -replace '\\\\\?\\', '')`"" + `
    "`r`n  Explicit Permissions List:  `"$($interpreted_save_file -replace '\\\\\?\\', '')`""
