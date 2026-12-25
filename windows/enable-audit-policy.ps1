# Enables the Windows audit policy and command-line logging this lab's detection
# relies on. No Sysmon required. Run as Administrator on each monitored host.

$cats = "Process Creation","Logon","Account Lockout","User Account Management",
        "Security Group Management","Kerberos Authentication Service","Kerberos Service Ticket Operations"
foreach ($c in $cats) { auditpol /set /subcategory:"$c" /success:enable /failure:enable }

# Record the full command line in event 4688
$a = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit"
New-Item $a -Force | Out-Null
Set-ItemProperty $a -Name ProcessCreationIncludeCmdLine_Enabled -Value 1

# PowerShell script block logging
$k = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging"
New-Item $k -Force | Out-Null
Set-ItemProperty $k -Name EnableScriptBlockLogging -Value 1

Write-Host "Audit policy and command-line logging enabled."
