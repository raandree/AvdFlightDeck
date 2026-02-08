#Requires -Version 7.0
#Requires -Modules Pester

BeforeAll {
    $modulePath = Join-Path -Path $PSScriptRoot -ChildPath '..\..\modules\AVDHostPool.Logging\AVDHostPool.Logging.psd1'
    Import-Module $modulePath -Force
}

Describe 'AVDHostPool.Logging Module' {
    Context 'Initialize-AVDLog' {
        It 'Should create a log file and return its path' {
            $testDir = Join-Path -Path $TestDrive -ChildPath 'logs'
            $logPath = Initialize-AVDLog -LogDirectory $testDir -Level 'Debug'

            $logPath | Should -Not -BeNullOrEmpty
            Test-Path -Path $logPath | Should -BeTrue
        }

        It 'Should create the directory if it does not exist' {
            $testDir = Join-Path -Path $TestDrive -ChildPath 'newlogs'
            $logPath = Initialize-AVDLog -LogDirectory $testDir

            Test-Path -Path $testDir | Should -BeTrue
        }

        It 'Should write a header to the log file' {
            $testDir = Join-Path -Path $TestDrive -ChildPath 'headerlogs'
            $logPath = Initialize-AVDLog -LogDirectory $testDir

            $content = Get-Content -Path $logPath -Raw
            $content | Should -Match 'AVD Host Pool Deployment Log'
        }

        It 'Should include the log level in the header' {
            $testDir = Join-Path -Path $TestDrive -ChildPath 'levellogs'
            $logPath = Initialize-AVDLog -LogDirectory $testDir -Level 'Warning'

            $content = Get-Content -Path $logPath -Raw
            $content | Should -Match 'Warning'
        }
    }

    Context 'Write-AVDLog' {
        BeforeEach {
            $testDir = Join-Path -Path $TestDrive -ChildPath "writelogs_$(New-Guid)"
            Initialize-AVDLog -LogDirectory $testDir -Level 'Debug'
        }

        It 'Should write a message to the log file' {
            Write-AVDLog -Message 'Test message' -Level 'Information' -Component 'Test'

            $logPath = Get-AVDLogPath
            $content = Get-Content -Path $logPath -Raw
            $content | Should -Match 'Test message'
        }

        It 'Should include the component name in the log entry' {
            Write-AVDLog -Message 'Component test' -Level 'Information' -Component 'MyComponent'

            $logPath = Get-AVDLogPath
            $content = Get-Content -Path $logPath -Raw
            $content | Should -Match 'MyComponent'
        }

        It 'Should respect the log level filter' {
            $testDir2 = Join-Path -Path $TestDrive -ChildPath "filterlogs_$(New-Guid)"
            Initialize-AVDLog -LogDirectory $testDir2 -Level 'Warning'

            Write-AVDLog -Message 'Debug message' -Level 'Debug' -Component 'Test'
            Write-AVDLog -Message 'Warning message' -Level 'Warning' -Component 'Test'

            $logPath = Get-AVDLogPath
            $content = Get-Content -Path $logPath -Raw
            $content | Should -Not -Match 'Debug message'
            $content | Should -Match 'Warning message'
        }
    }

    Context 'Get-AVDLogPath' {
        It 'Should return the current log file path' {
            $testDir = Join-Path -Path $TestDrive -ChildPath "getpath_$(New-Guid)"
            $expectedPath = Initialize-AVDLog -LogDirectory $testDir

            $actualPath = Get-AVDLogPath
            $actualPath | Should -Be $expectedPath
        }
    }
}
