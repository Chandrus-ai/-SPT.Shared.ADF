<#
-- -----------------------------------------------------------------------------
-- =============================================================================
--                                                                              
-- FileName    : SetADFTriggersState.ps1
-- Description : This script sets the state (ON/OFF) of ADF Triggers.
--               Used in Azure DevOps Release Pipeline for ADF.
--               Only works when run on Self Hosted Agent VM as it stores
--               trigger state in a local file.
--                                                                              
-- =============================================================================

#>

#---------[Parameters]----------------------------------------------------------

Param(
  [Parameter(Mandatory=$true,Position=1)]
   [string]$DataFactoryName,
  [Parameter(Mandatory=$true,Position=2)]
   [string]$DataFactoryResourceGroupName,
  [Parameter(Mandatory=$true,Position=3)]
  [string]$State,
  [Parameter(Mandatory = $true,Position=4)] 
  [String] $armTemplate,
  [Parameter(Mandatory=$false,Position=5)]
  [string]$ReleaseIdentifier,  
  [Parameter(Mandatory=$false,Position=6)]
   [string]$TriggerFileLocation
)

Write-Output "Starting SetADFTriggersState"

Write-Output "Parameters:"
Write-Output " DataFactoryName:$DataFactoryName"
Write-Output " DataFactoryResourceGroupName:$DataFactoryResourceGroupName"
Write-Output " State:$State"
Write-Output " ReleaseIdentifier:$ReleaseIdentifier"
Write-Output " TriggerFileLocation:$TriggerFileLocation"

$df = Get-AzDataFactoryV2 -ResourceGroupName $DataFactoryResourceGroupName -Name $DataFactoryName -ErrorAction SilentlyContinue

$templateJson = Get-Content $armTemplate | ConvertFrom-Json
$resources = $templateJson.resources
$triggersADF = Get-AzDataFactoryV2Trigger -DataFactoryName $DataFactoryName -ResourceGroupName $DataFactoryResourceGroupName
$triggersTemplate = $resources | Where-Object { $_.type -eq "Microsoft.DataFactory/factories/triggers" }
$triggerNames = $triggersTemplate | ForEach-Object {$_.name.Substring(37, $_.name.Length-40)}
$activeTriggerNames = $triggersTemplate | Where-Object { $_.properties.runtimeState -eq "Started" -and ($_.properties.pipelines.Count -gt 0 -or $_.properties.pipeline.pipelineReference -ne $null)} | ForEach-Object {$_.name.Substring(37, $_.name.Length-40)}
$deletedtriggers = $triggersADF | Where-Object { $triggerNames -notcontains $_.Name }
$triggerstostop = $triggerNames | where { ($triggersADF | Select-Object name).name -contains $_ }


Write-Output "Data Factory:"
$df

if (!$df)
{
  # The Data Factory does not exist - skip the testing - most likely first time run creating target factory
  Write-Output "Data Factory $DataFactoryName does not exist in Resource Group $DataFactoryResourceGroupName."
}
else {
  #=======================================================================================
  # Get all the ADF triggers
  #=======================================================================================
  # When running with StartPriorEnabled we are only going to start the triggers that
  # were running before this Azure DevOps release started. We get this list from a file
  # that was previously saved to the local drive on the Azure DevOps agent VM.
  # For other States we process every trigger in the repository.
  #=======================================================================================
  Write-Output "Getting list of ADF Triggers to process..."
  If ($State -eq "StartPriorEnabled") {
    if (Test-Path -Path $TriggerFileLocation\trigger_state_$ReleaseIdentifier.txt) {
      Write-Output "Prior Triggers Enabled File $TriggerFileLocation\trigger_state_$ReleaseIdentifier.txt exists..."
      $triggersADF = Get-Content -Path $TriggerFileLocation\trigger_state_$ReleaseIdentifier.txt
    }
    else {
      Write-Output "Prior Triggers Enabled File $TriggerFileLocation\trigger_state_$ReleaseIdentifier.txt does not exist..."
    }
  }
  else {
    $triggersADF = Get-AzDataFactoryV2Trigger -DataFactoryName $DataFactoryName -ResourceGroupName $DataFactoryResourceGroupName
  }
  
  #=======================================================================================
  # Write out the list of triggers to process
  #=======================================================================================
   Write-Output "Contents of $TriggerFileLocation\trigger_state_$ReleaseIdentifier.txt..."
   $triggersADF
   
  if ($State -eq "StartAll") {
    Write-Output "Starting ADF Triggers..."
	#Start Active triggers - After cleanup efforts
    Write-Output "Starting active triggers"
    $activeTriggerNames | ForEach-Object { 
        Write-Output "Enabling trigger " $_
        Start-AzDataFactoryV2Trigger -ResourceGroupName $DataFactoryResourceGroupName -DataFactoryName $DataFactoryName -Name $_ -Force 
    }
    # $triggersADF | ForEach-Object { 
      # if ($_.Properties.Pipelines.Count -eq 0) {
        # Write-Output "No Associated Pipelines for Trigger $_.Name - start not attempted"
      # } 
      # else {
        # Write-Output "Starting Trigger: $_"
        # Start-AzDataFactoryV2Trigger -ResourceGroupName $DataFactoryResourceGroupName -DataFactoryName $DataFactoryName -Name $_ -Force 
        # Start-Sleep -s 10
      # }
    # }
  }
  elseif ($State -eq "StartPriorEnabled") {
    Write-Output "Starting ADF Triggers which were previously enabled (at the start of a release, for example)..."
  
     #Start Active triggers - After cleanup efforts
    Write-Output "Starting active triggers"
    $activeTriggerNames | ForEach-Object { 
        Write-Output "Enabling trigger " $_
        try {
            Start-AzDataFactoryV2Trigger -ResourceGroupName $DataFactoryResourceGroupName -DataFactoryName $DataFactoryName -Name $_ -Force
            } 
        catch {
            Write-Output "Failed to start trigger $_. Error: $($Error[0].Message)"
              }
    }
  } 
  elseif ($State -eq "Stop") {
    Write-Output "Stopping ADF Triggers..."
     $triggerstostop | ForEach-Object { 
        Write-Output "Disabling trigger " $_
        Stop-AzDataFactoryV2Trigger -ResourceGroupName $DataFactoryResourceGroupName -DataFactoryName $DataFactoryName -Name $_ -Force 
    }
  } 
  else {
    Write-Output "Invalid Action: $State"
  }
}

Write-Output "Ending SetADFTriggersState"