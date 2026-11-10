**Repository Link**:
TODO

**Original Author:**
Thalia Wood (twood@michaelcurrydesign.com)

**Contributors:**
- Thalia Wood (twood@michaelcurrydesign.com)

**Creation Date:**
2026-11-06

**Version:**
v1.0.0 (2026-11-10, Thalia Wood)

**Language:**
PowerShell

**Tool Name:**
Audit ACLs (List Explicit)

**Tool Purpose:**
Enumerate Windows Access Control Lists (ACLs, AKA file/folder permissions) and generate a pair of reports. One is as-is `icacls /save` output, which can be used to restore a permissions configuration. The other (and key purpose of the program) is a report file showing only paths that have explicit, non-inherited permissions set.

**Local Purpose Example:**
In our audit of permission groups, this is an ideal way to see where all permissions are set and inherited from, so we can make informed decisions about what to keep/replace/leave behind