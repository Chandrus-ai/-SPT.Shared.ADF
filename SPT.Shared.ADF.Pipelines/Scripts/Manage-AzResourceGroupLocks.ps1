<#
.SYNOPSIS
    This script manages Azure resource group locks, allowing you to delete locks from multiple resource groups
    or create a lock in multiple resource groups.

.DESCRIPTION
    The script performs the following actions based on the specified Operation:
    -   Delete: Deletes a specified lock from one or more resource groups.
    -   Create: Creates a specified lock in one or more resource groups.

.PARAMETER Operation
    Specifies the operation to perform: 'Delete' or 'Create'.

.PARAMETER ResourceGroupNamesForDelete
    An array of resource group names from which to delete the lock.
    This parameter can be passed as a comma-separated string or an array.

.PARAMETER LockNameToDelete
    The name of the lock to delete. Required when Operation is 'Delete'.

.PARAMETER ResourceGroupNamesForCreate
    An array of resource group names in which to create the lock. Required when Operation is 'Create'.

.PARAMETER LockNameToCreate
    The name of the lock to create. Required when Operation is 'Create'.

.PARAMETER LockLevel
    The level of the lock to create (either 'ReadOnly' or 'CanNotDelete').
    Required when Operation is 'Create'.

.PARAMETER LockNotes
    Notes to add to the lock when creating it. Required when Operation is 'Create'.

.PARAMETER WaitSeconds
    The number of seconds to wait after each Azure operation (delete or create).  Optional.

.EXAMPLE
    # Delete a lock named 'myLock' from resource groups 'myResourceGroup1' and 'myResourceGroup2':
    .\ResourceGroupLockManager.ps1 `
        -Operation 'Delete' `
        -ResourceGroupNamesForDelete 'myResourceGroup1,myResourceGroup2' `
        -LockNameToDelete 'myLock' `
        -WaitSeconds 10

    # Create a 'ReadOnly' lock named 'myLock' in resource groups 'myResourceGroup1' and 'myResourceGroup2':
    .\ResourceGroupLockManager.ps1 `
        -Operation 'Create' `
        -ResourceGroupNamesForCreate @('myResourceGroup1', 'myResourceGroup2') `
        -LockNameToCreate 'myLock' `
        -LockLevel 'ReadOnly' `
        -LockNotes 'Created by automation' `
        -WaitSeconds 5
#>

#Requires -Modules Az.Accounts, Az.Resources

#region Parameters
[CmdletBinding()]
param (
    [Parameter(Mandatory = $true)]
    [ValidateSet('Delete', 'Create')]
    [string]$Operation,

    [Parameter(ParameterSetName = 'DeleteLock')]
    [string[]]$ResourceGroupNamesForDelete,

    [Parameter(ParameterSetName = 'DeleteLock')]
    [string]$LockNameToDelete,

    [Parameter(ParameterSetName = 'CreateLock')]
    [string[]]$ResourceGroupNamesForCreate,

    [Parameter(ParameterSetName = 'CreateLock')]
    [string]$LockNameToCreate,

    [Parameter(ParameterSetName = 'CreateLock')]
    [ValidateSet('ReadOnly', 'CanNotDelete')]
    [string]$LockLevel,

    [Parameter(ParameterSetName = 'CreateLock')]
    [string]$LockNotes,

    [Parameter(Mandatory = $false)]
    [int]$WaitSeconds = 0  # Default value is 0 (no wait)
)
#endregion

#region Connect to Azure
try {
    Write-Verbose "Connecting to Azure..."
    Connect-AzAccount | Out-Null
    Write-Verbose "Successfully connected to Azure."
}
catch {
    Write-Error "Failed to connect to Azure: $($_.Exception.Message)"
    Throw
}
#endregion

#region Main Logic
switch ($Operation) {
    'Delete' {
        # Check for mandatory parameters
        if (-not $ResourceGroupNamesForDelete -or -not $LockNameToDelete) {
            Throw "-ResourceGroupNamesForDelete and -LockNameToDelete are required for the Delete operation."
        }
        #region Delete Lock
        Write-Host "Operation: Delete Lock"
        Write-Host "Deleting lock '$LockNameToDelete' from the following resource groups:"
        foreach ($resourceGroup in $ResourceGroupNamesForDelete) {
            Write-Host "- $resourceGroup"
        }

        foreach ($resourceGroup in $ResourceGroupNamesForDelete) {
            try {
                Write-Verbose "Deleting lock '$LockNameToDelete' from resource group '$resourceGroup'..."
                $lock = Get-AzResourceLock -ResourceGroupName $resourceGroup -LockName $LockNameToDelete -ErrorAction SilentlyContinue
                if ($lock) {
                    Remove-AzResourceLock -LockName $LockNameToDelete -ResourceGroupName $resourceGroup -Force
                    Write-Host "Successfully deleted lock '$LockNameToDelete' from resource group '$resourceGroup'."
                     if ($WaitSeconds -gt 0) {
                        Write-Verbose "Waiting $WaitSeconds seconds..."
                        Start-Sleep -Seconds $WaitSeconds
                    }
                }
                else {
                    Write-Host "Lock '$LockNameToDelete' not found in resource group '$resourceGroup'. Nothing to delete."
                }
            }
            catch {
                Write-Error "Error deleting lock from resource group '$resourceGroup': $($_.Exception.Message)"
            }
        }
        #endregion
    }
    'Create' {
        # Check for mandatory parameters
        if (-not $ResourceGroupNamesForCreate -or -not $LockNameToCreate -or -not $LockLevel -or -not $LockNotes) {
            Throw "-ResourceGroupNamesForCreate, -LockNameToCreate, -LockLevel, and -LockNotes are required for the Create operation."
        }
        #region Create Lock
        Write-Host "Operation: Create Lock"
        Write-Host "Creating lock '$LockNameToCreate' in the following resource groups with level '$LockLevel' and notes '$LockNotes':"
        foreach ($resourceGroup in $ResourceGroupNamesForCreate) {
            Write-Host "- $resourceGroup"
        }

        foreach ($resourceGroup in $ResourceGroupNamesForCreate) {
            try {
                Write-Verbose "Creating lock '$LockNameToCreate' in resource group '$resourceGroup'..."
                New-AzResourceLock -LockName $LockNameToCreate -ResourceGroupName $resourceGroup -Level $LockLevel -Notes $LockNotes -Force
                Write-Host "Successfully created lock '$LockNameToCreate' in resource group '$resourceGroup'."
                 if ($WaitSeconds -gt 0) {
                    Write-Verbose "Waiting $WaitSeconds seconds..."
                    Start-Sleep -Seconds $WaitSeconds
                }
            }
            catch {
                Write-Error "Failed to create lock in resource group '$resourceGroup': $($_.Exception.Message)"
            }
        }
        #endregion
    }
}
#endregion

Write-Host "Script completed."