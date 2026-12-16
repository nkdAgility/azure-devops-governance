#Requires -Modules Pester
# Interactive re-sign-in when the az session's refresh token is rejected.

BeforeAll {
    $repoRoot = Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $repoRoot 'system/NKDAgility.AzureDevOps.Governance/NKDAgility.AzureDevOps.Governance.psd1') -Force
}

Describe 'Invoke-AdoEntraInteractiveSignIn' {
    BeforeEach {
        InModuleScope NKDAgility.AzureDevOps.Governance { $script:AdoEntraSignInAttempted = $false }
    }

    It 'does nothing for a reason a sign-in cannot fix' {
        InModuleScope NKDAgility.AzureDevOps.Governance {
            Mock Test-AdoInteractiveHost { $true }
            Mock az { }
            Invoke-AdoEntraInteractiveSignIn -Reason 'AADSTS50020: user account does not exist in tenant.' | Should -BeFalse
            Should -Invoke az -Times 0
        }
    }

    It 'does not prompt on a non-interactive host' {
        InModuleScope NKDAgility.AzureDevOps.Governance {
            Mock Test-AdoInteractiveHost { $false }
            Mock az { }
            Invoke-AdoEntraInteractiveSignIn -Reason 'AADSTS70043: The refresh token has expired.' | Should -BeFalse
            Should -Invoke az -Times 0
        }
    }

    It 'signs in to the session tenant on sign-in frequency expiry, once per session' {
        InModuleScope NKDAgility.AzureDevOps.Governance {
            Mock Test-AdoInteractiveHost { $true }
            Mock az { $global:LASTEXITCODE = 0; '{"tenant":"t-1","user":"u@x.com"}' } -ParameterFilter { $args -contains 'show' }
            Mock az { $global:LASTEXITCODE = 0 } -ParameterFilter { $args -contains 'login' }
            Mock Write-Host { }
            Invoke-AdoEntraInteractiveSignIn -Reason 'AADSTS70043: The refresh token has expired.' | Should -BeTrue
            Should -Invoke az -ParameterFilter { $args -contains 'login' -and $args -contains 't-1' } -Times 1
            Invoke-AdoEntraInteractiveSignIn -Reason 'AADSTS70043: again.' | Should -BeFalse
            Should -Invoke az -ParameterFilter { $args -contains 'login' } -Times 1
        }
    }
}

Describe 'Test-AdoInteractiveHost' {
    It 'is false when switched off' {
        InModuleScope NKDAgility.AzureDevOps.Governance {
            $env:GOVERNANCE_NO_INTERACTIVE_SIGNIN = '1'
            try { Test-AdoInteractiveHost | Should -BeFalse } finally { Remove-Item Env:GOVERNANCE_NO_INTERACTIVE_SIGNIN }
        }
    }
}
