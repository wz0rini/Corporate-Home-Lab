# ==============================================================================
# Active Directory Automated Bulk User Onboarding
# Target OU: OU=Standard_Users,OU=Users,OU=Corp_Objects,DC=lab,DC=pwr,DC=com
# =============================================================================
param(
    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path $_})]
    [string]$CsvPath
)


$TargetOU = "OU=Standard_Users,OU=Users,OU=Corp_Objects,DC=lab,DC=pwr,DC=com"
$SecurePassword = Read-Host -Prompt "Enter temporary password" -AsSecureString
$Users = Import-Csv -Path $CsvPath

foreach ($User in $Users) {
    $ExistingUser = Get-ADUser -Filter "SamAccountName -eq '$($User.Username)'"

    if ($ExistingUser) {
        Write-Host "User '$($User.Username)' already exists. Skipping..."
    } else {
        try {
            New-ADUser -Name "$($User.FirstName) $($User.LastName)" `
                       -GivenName $User.FirstName `
                       -Surname $User.LastName `
                       -SamAccountName $User.Username `
                       -UserPrincipalName "$($User.Username)@lab.pwr.com" `
                       -Path $TargetOU `
                       -AccountPassword $SecurePassword `
                       -Enabled $true `
                       -ChangePasswordAtLogon $true `
                       -Department $User.Department `
                       -Title $User.JobTitle `
                       -ErrorAction Stop

            Write-Host "[SUCCESS] Created user: $($User.Username) ($($User.FirstName) $($User.LastName))" -ForegroundColor Green
        }
        catch {
            Write-Host "[FAILED] $($User.Username): $($_.Exception.Message)" -ForegroundColor Red
            Write-Host "Check if an incomplete (disabled) account was left in AD." -ForegroundColor Yellow
        }
    }
}

               
