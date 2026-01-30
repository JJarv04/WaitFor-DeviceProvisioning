# WaitFor-DeviceProvisioning.ps1

## Overview

A configurable PowerShell monitoring script designed to run during MDT task sequences (But could be used elsewhere). It displays a full-screen UI that monitors a set of predefined detection definitions, ensuring devices are fully prepared before user access.

## Features

- **Real-time Monitoring**: Continuously checks installation status of predefined definitions
- **Extensible Definitions**: Definitions can be expanded modularly with multiple options for filtering, display & detection.
- **Elapsed/Timeout Timer**: Displays elapsed time and remaining timeout period
- **Skip/Continue Button**: Allows administrators to bypass the wait screen if needed
- **Flexible Filtering**: Filter applications by type, group, or ID via script parameters
- **PowerShell 5+ Compatible**: Works across Windows PowerShell 5 and PowerShell Core 7

## Prerequisites

- PowerShell 5.0 or later
- Administrator privileges (Where detection test requires)
- PresentationFramework assembly (included with .NET Framework)

## Parameters

```powershell
-WindowTitle <string>
    Display title for the monitoring window
    Default: "Device Provisioning.."

-TimeoutSeconds <int>
    Maximum wait duration in seconds before script exits
    Default: 3000 (50 minutes)

-GroupFilter <string[]>
    Filter applications by group: 'ALL', 'STU', 'STF'
    Default: 'ALL'
    Valid values: 'ALL', 'STU', 'STF'

-TypeFilter <string[]>
    Filter applications by type
    Valid values: 'Device Provisioning', 'MDM Application'

-IDFilter <string[]>
    Filter applications by custom ID

-LogFile <string>
    Path to output log file
    Default: "C:\Windows\Temp\Logs\WaitFor-Universal.log"
```

## Usage Examples

### Monitor all applications
```powershell
.\WaitFor-Universal.ps1
```

### Monitor only Device Provisioning items
```powershell
.\WaitFor-Universal.ps1 -TypeFilter 'Device Provisioning'
```

### Monitor only MDM Applications with custom timeout
```powershell
.\WaitFor-Universal.ps1 -TypeFilter 'MDM Application' -TimeoutSeconds 1800
```

### Monitor specific groups (STU = Student devices)
```powershell
.\WaitFor-Universal.ps1 -GroupFilter 'STU'
```

### Custom window title and 30-minute timeout
```powershell
.\WaitFor-Universal.ps1 -WindowTitle "Finalizing Your Device.." -TimeoutSeconds 1800
```

## Configuration

Edit the `$Applications` array in the script to add or modify monitored items. Each application entry can consist of:

- **ID**: Optional ID used for filtering
- **Name**: Display name in the UI
- **Type**: Category, used for filtering and displayed in UI (Device Provisioning or MDM Application)
- **Group**: Logical grouping, used for filtering (ALL, STU, STF, etc.)
- **FriendlyCriteria**: Human-readable description of detection method
- **TestScript**: ScriptBlock containing detection logic (ScriptBlock retval true == detected)

### Example Application Entry

```powershell
@{
    ID               = $null
    Group            = "ALL"
    Name             = "Custom App"
    Type             = "MDM Application"
    FriendlyCriteria = "C:\Program Files\CustomApp\app.exe"
    TestScript       = {
        Test-Path "C:\Program Files\CustomApp\app.exe"
    }
}
```

## Exit Codes

| Code | Meaning |
|------|---------|
| 0 | Success - All applications detected or user skipped |
| 1 | Failure - Timeout reached before all apps installed |

## UI Status Indicators

| Status | Meaning |
|--------|---------|
| ⏳ Pending | Application not yet detected |
| ✔ Complete | Application detected and ready |


## Notes
- All applications must be detected within the timeout period for successful exit
- The Skip button allows users to force completion regardless of detection status

## Author

JJA | January 2026
