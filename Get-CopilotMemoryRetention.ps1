<#
.SYNOPSIS
Lists, in read-only mode, the Microsoft Purview app retention policies and flags the ones that mention Copilot.

.DESCRIPTION
Part of the Copilot memory profile in Work IQ comes from Copilot chat history.
This script gives a snapshot of the Purview app retention policies that apply
to AI apps (Microsoft Copilot experiences, Enterprise AI apps, Other AI apps).

The script:
  - imports the ExchangeOnlineManagement module;
  - connects to Security & Compliance PowerShell with Connect-IPPSSession
    (unless -SkipConnection is used);
  - reads the policies with Get-AppRetentionCompliancePolicy;
  - searches every property of every policy for a text pattern ('Copilot' by default);
  - returns one PowerShell object per policy and can write a simple HTML report.

The script never modifies the tenant. It does not tell how retention interacts
with Work IQ memory: it only shows which app retention policies exist and whether
they mention Copilot.

.PARAMETER SkipConnection
Do not import the module and do not call Connect-IPPSSession. Use this switch when
a Security & Compliance PowerShell session is already open in the current window.

.PARAMETER Pattern
Text searched (case insensitive) in the property values of each policy.
Default value: Copilot.

.PARAMETER HtmlReportPath
Path of a local HTML report to write. The file is written only when this parameter
is provided. Supports -WhatIf and -Confirm. No change is ever made to the tenant.

.EXAMPLE
.\Get-CopilotMemoryRetention.ps1 -InformationAction Continue

Connects to Security & Compliance PowerShell, reads the app retention policies and
returns one object per policy, with a summary line.

.EXAMPLE
.\Get-CopilotMemoryRetention.ps1 -HtmlReportPath .\copilot-retention.html

Returns the objects and writes a simple HTML report in the current folder.

.EXAMPLE
.\Get-CopilotMemoryRetention.ps1 -SkipConnection -Pattern 'M365Copilot' | Where-Object -Property MentionsPattern -EQ $true

Reuses an open session and keeps only the policies that mention M365Copilot.

.EXAMPLE
.\Get-CopilotMemoryRetention.ps1 -HtmlReportPath .\copilot-retention.html -WhatIf

Reads the policies and shows what would be written, without creating the HTML file.

.OUTPUTS
PSCustomObject with the properties PolicyName, Pattern, MentionsPattern,
MatchedProperties and Policy (the original object returned by Get-AppRetentionCompliancePolicy).

.NOTES
Required module: ExchangeOnlineManagement (recent version that provides Get-AppRetentionCompliancePolicy).
Required access: a Purview role that grants read access to retention policies.
Read-only: no change is made to the tenant.

.LINK
https://learn.microsoft.com/fr-fr/purview/retention-policies-copilot

.LINK
https://trivium365.com/blog/memoire-copilot-work-iq-enhanced-personalization/
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter()]
    [switch]$SkipConnection,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$Pattern = 'Copilot',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$HtmlReportPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function ConvertTo-FlatString {
    <#
    .SYNOPSIS
    Converts a property value to a single string so it can be searched.
    .PARAMETER InputValue
    Value to convert. Collections are joined with '; '.
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter()]
        [AllowNull()]
        [object]$InputValue
    )

    if ($null -eq $InputValue) {
        return ''
    }
    if ($InputValue -is [string]) {
        return $InputValue
    }
    if ($InputValue -is [System.Collections.IEnumerable]) {
        $parts = [System.Collections.Generic.List[string]]::new()
        foreach ($item in $InputValue) {
            $parts.Add([string]$item)
        }
        return ($parts -join '; ')
    }
    return [string]$InputValue
}

if (-not $SkipConnection) {
    if (-not (Get-Module -ListAvailable -Name ExchangeOnlineManagement)) {
        throw 'The ExchangeOnlineManagement module was not found. Install a recent version, then run the script again.'
    }
    Write-Verbose -Message 'Importing the ExchangeOnlineManagement module.'
    Import-Module -Name ExchangeOnlineManagement
    Write-Verbose -Message 'Connecting to Security & Compliance PowerShell (Connect-IPPSSession).'
    Connect-IPPSSession
}

if (-not (Get-Command -Name Get-AppRetentionCompliancePolicy -ErrorAction SilentlyContinue)) {
    throw 'Get-AppRetentionCompliancePolicy is not available. Update ExchangeOnlineManagement and make sure a Security & Compliance PowerShell session is open.'
}

Write-Verbose -Message 'Reading app retention policies (Get-AppRetentionCompliancePolicy).'
$policies = @(Get-AppRetentionCompliancePolicy)

$results = [System.Collections.Generic.List[object]]::new()
foreach ($policy in $policies) {
    $matchedNames = [System.Collections.Generic.List[string]]::new()
    foreach ($property in $policy.PSObject.Properties) {
        try {
            $text = ConvertTo-FlatString -InputValue $property.Value
        }
        catch {
            Write-Verbose -Message ("Property '{0}' could not be read: {1}" -f $property.Name, $_.Exception.Message)
            continue
        }
        if ($text.IndexOf($Pattern, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
            $matchedNames.Add($property.Name)
        }
    }

    $nameProperty = $policy.PSObject.Properties['Name']
    if ($null -ne $nameProperty -and $null -ne $nameProperty.Value) {
        $policyName = [string]$nameProperty.Value
    }
    else {
        $policyName = '(unknown)'
    }

    $results.Add([PSCustomObject]@{
            PSTypeName        = 'CopilotMemoryRetentionCheck.Policy'
            PolicyName        = $policyName
            Pattern           = $Pattern
            MentionsPattern   = ($matchedNames.Count -gt 0)
            MatchedProperties = ($matchedNames -join ', ')
            Policy            = $policy
        })
}

$matchingCount = @($results | Where-Object -Property MentionsPattern -EQ $true).Count

if ($results.Count -eq 0) {
    Write-Warning -Message 'No app retention policy was found. Copilot interactions are not covered by any app retention policy.'
}
elseif ($matchingCount -eq 0) {
    Write-Warning -Message ("No app retention policy mentions '{0}'. The chats that feed Copilot memory may not be covered by any app retention policy." -f $Pattern)
}

Write-Information -MessageData ("{0} app retention policy(ies) read; {1} mention '{2}'." -f $results.Count, $matchingCount, $Pattern)

if ($PSBoundParameters.ContainsKey('HtmlReportPath')) {
    if ($PSCmdlet.ShouldProcess($HtmlReportPath, 'Write local HTML report')) {
        $generatedOn = Get-Date -Format 'yyyy-MM-dd HH:mm'
        $encodedPattern = [System.Net.WebUtility]::HtmlEncode($Pattern)
        $head = '<style>body{font-family:Segoe UI,Arial,sans-serif;margin:24px}table{border-collapse:collapse}th,td{border:1px solid #999;padding:4px 8px;text-align:left}th{background:#eee}</style>'
        $preContent = '<h1>Copilot app retention policies</h1><p>Generated on {0}. Read-only snapshot. Pattern: {1}. Policies read: {2}. Policies mentioning the pattern: {3}.</p>' -f $generatedOn, $encodedPattern, $results.Count, $matchingCount
        $html = $results |
            Select-Object -Property PolicyName, MentionsPattern, MatchedProperties |
            ConvertTo-Html -Title 'Copilot app retention policies' -Head $head -PreContent $preContent
        $html | Out-File -FilePath $HtmlReportPath -Encoding utf8
        Write-Verbose -Message ("HTML report written to '{0}'." -f $HtmlReportPath)
    }
}

Write-Output -InputObject $results.ToArray()
