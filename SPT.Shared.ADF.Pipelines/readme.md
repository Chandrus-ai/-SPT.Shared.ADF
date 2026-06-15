# ADF Release & Hotfix Workflow

**Standard Release Path**
- Source of Truth: The Master branch is the ultimate source of truth. All merges here require PDM Approval.

- Development: All work happens in spt_stockplanning_adf_collab. Developers branch out to feature/* and merge back via PR.

- Deployment: 
  1. Click Publish in the ADF UI while on the collab branch to update adf_publish.
  2. Create a versioned release branch (e.g., releases/release-3.0.1) from adf_publish.
  3. Trigger the CI/CD pipeline to deploy to the prod environment.

- Synchronization: Once Production is updated, merge the collab branch into Master.

**Hotfix Path**
- Origin: Create a branch hotfixes/hotfix-x.x.x directly from Master to ensure no "work-in-progress" features from the collab branch are included.

- Development: Fix the ADF Pipeline code directly in the branch (via ADF UI without publishing).

- Automated Publish: 
  1. Run the Hotfix Sync Pipeline while targeting your hotfixes/hotfix-x.x.x branch.
  2. Select Base Branch: Choose the existing release branch you want to patch (e.g., releases/release-3.0.0).
  3. Version Number: Enter the new patch version (e.g., 1).
  4. The Pipeline will: Build the ARM templates, create releases/release-3.0.0.1, and trigger the deployment.

- Cleanup: 
  1. Merge the Hotfix branch back into Master.
  2. Merge Master into spt_stockplanning_adf_collab to ensure the fix is present for future development.

:::mermaid
graph TD
    %% Global Styling
    classDef main fill:#f9f,stroke:#333,stroke-width:2px;
    classDef branch fill:#e1f5fe,stroke:#01579b;
    classDef auto fill:#e8f5e9,stroke:#2e7d32,stroke-dasharray: 5 5;
    classDef prod fill:#c8e6c9,stroke:#2e7d32;

    subgraph Standard_Release_Flow [Standard Release Cycle]
        M[Master Branch]:::main -- "Source of Truth" --> COLLAB[collab branch]:::branch
        COLLAB --> FB[Feature Branches]:::branch
        FB -- "PR & Merge" --> COLLAB
        COLLAB -- "Publish in ADF UI" --> PUB[adf_publish]:::branch
        PUB -- "Create Release" --> REL[releases/release-X.X]:::branch
        REL -- "Manual Trigger" --> DEPLOY[[Deploy Pipeline]]:::auto        
        DEPLOY -- "CI/CD" --> PROD((Production)):::prod
    end

    subgraph Hotfix_Flow [Emergency Hotfix Cycle - Automated]
        M -- "Branch" --> HF[hotfixes/hotfix-X.X]:::branch
        HF -- "Manual Trigger" --> SYNC_H[[Hotfix Pipeline]]:::auto
        
        %% New Automated Logic
        SYNC_H -- "Builds ARM from HF Branch" --> SYNC_H
        SYNC_H -- "Injects into Base Release" --> REL_NEW[releases/release-X.X.P]:::branch
        
        REL_NEW -- "Auto-Trigger" --> DEPLOY[[Deploy Pipeline]]:::auto        
        
        HF -- "1.Merge" --> M
        M -- "2.Sync" --> COLLAB
    end

    %% Legend
    subgraph Legend
        direction LR
        L1[Dashed = Automated Pipeline Step]:::auto
    end
:::