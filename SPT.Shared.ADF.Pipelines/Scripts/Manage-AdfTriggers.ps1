<#
.SYNOPSIS
Manages the state (Start or Stop) of one or more Azure Data Factory triggers.

.DESCRIPTION
This script connects to Azure (via the pipeline's service connection),
takes the Resource Group name, Data Factory name, a comma-separated string
of trigger names, and an action (Start or Stop) as input. It then iterates
through the provided trigger names and performs the specified action on each.

.PARAMETER ResourceGroupName
The name of the Azure Resource Group where the Data Factory is located.

.PARAMETER DataFactoryName
The name of the Azure Data Factory instance.

.PARAMETER TriggerNames
A comma-separated string of the names of the triggers to manage.
Example: "TriggerA,TriggerB,TriggerC"

.PARAMETER Action
The action to perform on the triggers. Must be either "Start" or "Stop".
Case-insensitive.

.EXAMPLE
.\Manage-AdfTriggers.ps1 -ResourceGroupName "my-adf-rg" -DataFactoryName "my-data-factory" -TriggerNames "TriggerDaily,TriggerHourly" -Action "Stop"

.EXAMPLE
.\Manage-AdfTriggers.ps1 -ResourceGroupName "prod-rg" -DataFactoryName "prod-adf" -TriggerNames "TriggerMonthly" -Action "Start"

.NOTES
Requires the Az.DataFactory PowerShell module.
Assumes authentication is handled by the environment (e.g., Azure Pipelines service connection).
#>
[CmdletBinding()]
Param(
    [Parameter(Mandatory=$true)]
    [string]$ResourceGroupName,

    [Parameter(Mandatory=$true)]
    [string]$DataFactoryName,

    [Parameter(Mandatory=$true)]
    [string]$TriggerNames,

    [Parameter(Mandatory=$true)]
    [ValidateSet("Start", "Stop", IgnoreCase=$true)]
    [string]$Action
)

# Ensure the Az.DataFactory module is available
# In Azure Pipelines, this is usually pre-installed or can be added via a task
# If running locally, you might need: Install-Module -Name Az.DataFactory -Force -AllowClobber

Write-Host "Connecting to Azure Data Factory '$DataFactoryName' in Resource Group '$ResourceGroupName'"

# Split the comma-separated string into an array of trigger names
$triggerNameArray = $TriggerNames.Split(',') | Where-Object { $_.Trim() -ne "" }

if ($triggerNameArray.Count -eq 0) {
    Write-Host "No valid trigger names provided in the input string '$TriggerNames'. Exiting script."
    exit 0 # Exit successfully if no triggers to process
}

Write-Host "Requested action: $($Action)"
Write-Host "Triggers to process: $($triggerNameArray -join ', ')"

$actionSuccessful = $true # Flag to track overall success

foreach ($triggerName in $triggerNameArray) {
    $trimmedTriggerName = $triggerName.Trim()
    if ([string]::IsNullOrWhiteSpace($trimmedTriggerName)) {
        continue # Skip empty entries from splitting
    }

    Write-Host "Processing trigger: '$trimmedTriggerName'"

    try {
        if ($Action -ieq "Stop") {
            Write-Host "Attempting to stop trigger: '$trimmedTriggerName'"
            Stop-AzDataFactoryV2Trigger -ResourceGroupName $ResourceGroupName -DataFactoryName $DataFactoryName -Name $trimmedTriggerName -Force -ErrorAction Stop
            Write-Host "Successfully stopped trigger: '$trimmedTriggerName'" -ForegroundColor Green
        } elseif ($Action -ieq "Start") {
            Write-Host "Attempting to start trigger: '$trimmedTriggerName'"
            Start-AzDataFactoryV2Trigger -ResourceGroupName $ResourceGroupName -DataFactoryName $DataFactoryName -Name $trimmedTriggerName -Force -ErrorAction Stop
            Write-Host "Successfully started trigger: '$trimmedTriggerName'" -ForegroundColor Green
        }
    }
    catch {
        Write-Host "Failed to perform action '$Action' on trigger '$trimmedTriggerName'. Error: $($_.Exception.Message)" -ForegroundColor Red
        $actionSuccessful = $false # Mark overall process as failed
        # Decide if you want to stop processing other triggers on error
        # break # Uncomment to stop processing on the first error
    }
}

# Set pipeline exit code based on overall success
if ($actionSuccessful) {
    Write-Host "All requested trigger actions completed."
    exit 0 # Success
} else {
    Write-Host "One or more trigger actions failed. Check logs for details." -ForegroundColor Red
    exit 1 # Failure
}

