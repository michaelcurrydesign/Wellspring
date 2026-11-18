<div align="center">

# [Wellspring]
A focused PowerShell utility to identify explicit (i.e. non-inherited) permissions in Windows ACLs.

Written by [Thalia Wood], originally for [Michael Curry Design Inc.][MCD]

![GitHub Release](https://img.shields.io/github/v/release/twood-mcd/wellspring?logo=github)
![GitHub Release Date](https://img.shields.io/github/release-date/twood-mcd/wellspring?logo=github)

</div>

## Overview
Wellspring is a simple script with a simple goal: find the source of every filesystem permission on its target path quickly, cleanly, and reliably. Tools like [AccessEnum] cover more ground than that mission needs, while [icacls] doesn't have a native way to filter for explicit permissions only.

Wellspring requires PowerShell 5.1 or higher, and is of course fully supported for use with WinRM.

It generates two timestamped output files:
- A report listing all paths with explicit perms, and every explicit perm on it
- A full `icacls /save` report, for documentation and recovery

## Installation
For the time being, GitHub is the only source for Wellspring. The script can be downloaded manually from the [latest release], or with PowerShell.

```powershell
Invoke-WebRequest -Uri "https://raw.githubusercontent.com/twood-mcd/wellspring/main/src/wellspring.ps1" -OutFile "C:\path\to\your\wellspring.ps1"
```
The script can of course be invoked using the invocation operator (`& C:\path\to\wellspring.ps1 <args>`), but if you prefer to call it by name you can add it to your PATH. To do so, navigate to or create (not covered here) a folder on your PATH on the target machine, and create a new file inside it named `wellspring.bat`. Open the file, and write the following contents:
```batch
@ECHO OFF
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\path\to\your\wellspring.ps1" %*
```
Open a fresh terminal and it will be callable directly.

## Use
All examples will call Wellspring from the PATH, but know that any call to `wellspring` can be replaced by `& C:\path\to\your\wellspring.ps1`.

To get the installed version, run
```powershell
wellspring -Version
```

Wellspring accepts two required arguments:
- `TargetPath`: First argument. A valid directory path. This is the directory that will be recursively analyzed.
- `ReportPath`: Second argument. A valid directory path. This is where output reports will be created.

Note that at this time Wellspring does not support running on individual files or non-recursively, but that it is planned for a future update.

**Example:**
```powershell
wellspring 'C:\path\to\your\target\dir' 'C:\path\to\your\reports\dir'
```


It's that easy!

> [!NOTE]
> Speed will vary considerably environment to environment, and especially by whether or not the script is executing on the target machine. Always [run on the target machine][Enter-PSSession] if you can, the difference is night and day.
>
> For a rough order of magnitude of speed, my own configuration runs around ~0.00007-0.00008 seconds per path checked (around 13k paths/second), depending on the density of paths with explicit perms. Higher explicit perm density necessarily increases runtime.

> [!NOTE]
> Windows evaluates drive-letter-only paths differently than others. `C:` and `C:\` potentially point different places, if you are intending to path to the C: drive, use `C:\`. Make sure you've got the backslash!

## License
TBD, all rights reserved until decided



<!-- Links -->
[AccessEnum]: https://learn.microsoft.com/en-us/sysinternals/downloads/accessenum
[icacls]: https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/icacls
[Enter-PSSession]: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/enter-pssession?view=powershell-7.6

<!-- Key References -->
[Wellspring]: https://github.com/twood-mcd/Wellspring
[Thalia Wood]: https://github.com/polygeist111
[MCD]: https://www.michaelcurrydesign.com
[Latest Release]: https://github.com/twood-mcd/wellspring/releases/latest