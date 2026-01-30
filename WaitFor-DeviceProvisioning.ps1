<#
@Filename   : WaitFor-DeviceProvisioning.ps1
@Author     : JJA
@Date       : 01/2026

.SYNOPSIS
    Configurable script which will wait for and monitor a set of predefined detection definitions
    and exit once all are evaluated as successful.

.NOTES 
    "Device Provisioning | Waiting for hybrid join and MDM enrolment.."
    "Device Provisioning | Waiting for cloud dependancies.."

#>

param(
    [string]$WindowTitle = "Device Provisioning..",
    [string]$TimeoutSeconds = 3000, # (50 minutes)
    [ValidateSet('ALL', 'STU', 'STF')]
    [string[]]$GroupFilter = 'ALL',
    [ValidateSet('Device Provisioning', 'MDM Application')]
    [string[]]$TypeFilter,
    [string[]]$IDFilter,
    [string]$LogFile = "C:\Windows\Temp\Logs\WaitFor-DeviceProvisioning.log"
)

#=================================================================================================
# Configurables ==================================================================================

# UI Refresh interval (seconds)
$UIRefreshInterval = 1
# App Detections Refresh interval (seconds)
$ADRefreshInterval = 60

# Item definitions 
$ItemDefinitions = @(
    @{
        ID               = $null
        Group            = "ALL"
        Name             = "Active Directory Domain Join"
        Type             = "Device Provisioning"
        FriendlyCriteria = "dsregcmd /status -> DomainJoined:YES"
        TestScript       = {
            $status = dsregcmd /status
            $status -match "DomainJoined\s*:\s*YES"
        }
    },
    @{
        ID               = $null
        Group            = "ALL"
        Name             = "Microsoft Entra Hybrid Join"
        Type             = "Device Provisioning"
        FriendlyCriteria = "dsregcmd /status -> AzureADJoined:YES && DomainJoined:YES"
        TestScript       = {
            $status = dsregcmd /status
            $status -match "AzureADJoined\s*:\s*YES" -and $status -match "DomainJoined\s*:\s*YES"
        }
    },
    @{
        ID               = $null
        Group            = "ALL"
        Name             = "Intune Enrolment Provider GUID"
        Type             = "Device Provisioning"
        FriendlyCriteria = "HKLM:\SOFTWARE\Microsoft\EnterpriseResourceManager\Tracked\{ProviderGUID}"
        TestScript       = {
            $path = 'HKLM:\SOFTWARE\Microsoft\EnterpriseResourceManager\Tracked'
            $children = @()
            if (Test-Path $path) { $children = Get-ChildItem $path -ErrorAction SilentlyContinue }
            $children.Count -gt 0 -and [guid]::TryParse($children[0].PSChildName, [ref]([guid]::Empty))
        }
    },
    @{
        ID               = $null
        Group            = "ALL"
        Name             = "Intune Management Extension (IME)"
        Type             = "Device Provisioning"
        FriendlyCriteria = "C:\Program Files (x86)\Microsoft Intune Management Extension\IntuneManagementExtension.exe"
        TestScript       = {
            Test-Path "C:\Program Files (x86)\Microsoft Intune Management Extension\IntuneManagementExtension.exe"
        }
    },
    @{
        ID               = $null
        Group            = "ALL"
        Name              = "Company Portal"
        Type              = "MDM Application"
        FriendlyCriteria  = "Get-AppxPackage -AllUsers Microsoft.CompanyPortal"
        TestScript        = {
            Get-AppxPackage -AllUsers Microsoft.CompanyPortal
        }
    },
    @{
        ID               = $null
        Group            = "ALL"
        Name             = "Vivi Client"
        Type             = "MDM Application"
        FriendlyCriteria = "C:\Program Files\Vivi\vivi.exe"
        TestScript       = {
            Test-Path "C:\Program Files\Vivi\vivi.exe"
        }
    },
    @{
        ID               = $null
        Group            = "ALL"
        Name             = "ThreatDefence Agent (Revio)"
        Type             = "MDM Application"
        FriendlyCriteria = "C:\Program Files\TD Agent\tdagent.exe"
        TestScript       = {
            Test-Path "C:\Program Files\TD Agent\tdagent.exe"
        }
    },
    @{
        ID               = $null
        Group            = "STU"
        Name             = "Minecraft Education Edition"
        Type             = "MDM Application"
        FriendlyCriteria = "C:\Program Files\MinecraftEE\minecraftee.exe"
        TestScript       = {
            Test-Path "C:\Program Files\MinecraftEE\minecraftee.exe"
        }
    }    
)

# If provided, filter application list down to types specified in script params
if ($null -ne $TypeFilter) {
    $ItemDefinitions = $ItemDefinitions | Where-Object { $_.Type -in $TypeFilter}
}
# If provided, filter application list down to IDs specified in script params
if ($null -ne $IDFilter) {
    $ItemDefinitions = $ItemDefinitions | Where-Object { $_.ID -in $IDFilter }
}

# Guard against param filters nullifying the app list. If so, just exit.
if ($ItemDefinitions.count -eq 0) {
    Write-Output "Script params have filtered out all applications! Exiting.."
    exit 0
}

#=================================================================================================

Add-Type -AssemblyName PresentationFramework
$Xaml = @"
<Window
    xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
    Title="$WindowTitle"
    WindowStyle="None"
    WindowState="Maximized"
    ResizeMode="NoResize"
    Background="#0f3052"
    Foreground="White"
    FontFamily="Segoe UI">

    <Grid Margin="40">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <TextBlock
            Text="$WindowTitle"
            FontSize="32"
            FontWeight="Bold"/>

        <TextBlock
            Name="TimeoutLabel"
            Grid.Row="1"
            FontSize="16"
            Margin="0,20,0,0"/>

        <TextBlock
            Name="ElapsedLabel"
            Grid.Row="2"
            FontSize="16"
            Margin="0,0,0,20"/>
        
        <StackPanel Grid.Row="3">

            <ProgressBar
                Name="ProgressBar"
                Height="20"
                IsIndeterminate="True"
                Margin="0,0,0,20"/>

            <ListView Name="ItemList" FontSize="18">
                <ListView.View>
                    <GridView>
                        <GridViewColumn Header="Status" Width="200">
                            <GridViewColumn.CellTemplate>
                                <DataTemplate>
                                    <TextBlock Text="{Binding Status}" Foreground="{Binding Color}" FontWeight="Semibold"/>
                                </DataTemplate>
                            </GridViewColumn.CellTemplate>
                        </GridViewColumn>
                        <GridViewColumn Header="Type" Width="200" DisplayMemberBinding="{Binding Type}"/>
                        <GridViewColumn Header="Name" Width="400" DisplayMemberBinding="{Binding Name}"/>
                        <GridViewColumn Header="Detection Method" Width="Auto" DisplayMemberBinding="{Binding Detection}"/>
                    </GridView>
                </ListView.View>
            </ListView>

        </StackPanel>

        <Button
            Name="SkipButton"
            Grid.Row="4"
            Content="Skip / Continue"
            HorizontalAlignment="Right"
            Padding="20,10"
            FontSize="16"
            Margin="0,20,0,0"
            IsEnabled="True"/>
    </Grid>
</Window>
"@

#=================================================================================================

$Reader = New-Object System.Xml.XmlNodeReader ([xml]$Xaml)
$Window = [Windows.Markup.XamlReader]::Load($Reader)

$ItemList = $Window.FindName("ItemList")
$SkipBtn = $Window.FindName("SkipButton")
$TimeoutLabel = $Window.FindName("TimeoutLabel")
$ElapsedLabel = $Window.FindName("ElapsedLabel")
$ProgressBar = $Window.FindName("ProgressBar")

$ItemStatus = foreach ($Item in $ItemDefinitions) {
    [PSCustomObject]@{
        Name      = $Item.Name
        Type      = $Item.Type
        Status    = "$([char]0x23F3) Pending"
        Detection = $Item.FriendlyCriteria
        Color     = "#B45309"
        Test      = $Item.TestScript
    }
}
$ItemList.ItemsSource = $ItemStatus
$StartTime = Get-Date
$ExitCode = 1

$SkipBtn.Add_Click({
        Write-Output "User skipped waiting screen"
        $UiTimer.Stop()
        $DetectionTimer.Stop()
        $ExitCode = 0
        $Window.Close()
    })

#=================================================================================================

$UiTimer = New-Object System.Windows.Threading.DispatcherTimer
$UiTimer.Interval = [TimeSpan]::FromSeconds($UIRefreshInterval)
$UiTimer.Add_Tick({
        $Elapsed = (Get-Date) - $StartTime
        $Remaining = [TimeSpan]::FromSeconds($TimeoutSeconds) - $Elapsed
        
        $TimeoutLabel.Text = "Elapsed: {0}h {1}m" -f [int]$Elapsed.TotalHours, $Elapsed.Minutes
        $ElapsedLabel.Text = "Timeout in: {0}h {1}m" -f [int][Math]::Floor($Remaining.TotalHours), $Remaining.Minutes
    })

#=================================================================================================

$DetectionTimer = New-Object System.Windows.Threading.DispatcherTimer
$DetectionTimer.Interval = [TimeSpan]::FromSeconds($ADRefreshInterval)

# Use a named scriptblock so we can invoke it immediately, then let the timer invoke it on interval
$DetectionHandler = {
    $Elapsed = (Get-Date) - $StartTime
    foreach ($Item in $ItemStatus) {
        if ($Item.Status -ne "$([char]0x2714) Complete") {
            if (& $Item.Test) {
                $Item.Status = "$([char]0x2714) Complete"
                $Item.Color = "#0ac749"
                Write-Output "$($Item.Name) detected as completed"
            }
            else {
                $Item.Status = "$([char]0x23F3) Pending"
                $Item.Color = "#B45309"
            }
        }
    }
    $ItemList.Items.Refresh()

    # All installed
    if (($ItemStatus.Status | Where-Object { $_ -ne "$([char]0x2714) Complete" }).Count -eq 0) {
        Write-Output "All required MDM items completed"
        $ExitCode = 0
        $UiTimer.Stop()
        $DetectionTimer.Stop()
        $Window.Close()
    }

    # Timeout
    if ($Elapsed.TotalSeconds -ge $TimeoutSeconds) {
        Write-Output "Timeout reached before all items completed"
        $ExitCode = 1
        $UiTimer.Stop()
        $DetectionTimer.Stop()
        $Window.Close()
    }
}
$DetectionTimer.Add_Tick($DetectionHandler)
    
#=================================================================================================

$UiTimer.Start()

# Fire immediately then continue to configured interval
& $DetectionHandler
$DetectionTimer.Start()

$Window.ShowDialog() | Out-Null

#=================================================================================================

Write-Output "Script exiting with code $ExitCode"
exit $ExitCode
