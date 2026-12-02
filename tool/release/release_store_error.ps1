$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Get-AmeStoreRequestFailure {
    param([Management.Automation.ErrorRecord]$Failure, [string]$Token)
    $parts = [Collections.Generic.List[string]]::new()
    if ($Failure.Exception.PSObject.Properties['Response'] -and $Failure.Exception.Response) {
        $response = $Failure.Exception.Response
        if ($response.PSObject.Properties['StatusCode']) { $parts.Add("HTTP $([int]$response.StatusCode)") }
    }
    if ($Failure.ErrorDetails -and $Failure.ErrorDetails.Message) {
        try { $details = ConvertFrom-Json -InputObject $Failure.ErrorDetails.Message -AsHashtable }
        catch { $details = $null }
        if ($details -is [Collections.IDictionary]) {
            if ($details['error'] -is [Collections.IDictionary]) { $details = $details['error'] }
            foreach ($field in @('code', 'message')) {
                if ($details[$field] -is [string] -and $details[$field]) { $parts.Add($details[$field]) }
            }
            foreach ($detail in @($details['details']) | Select-Object -First 6) {
                if ($detail -is [string] -and $detail) { $parts.Add($detail) }
                elseif ($detail -is [Collections.IDictionary]) {
                    foreach ($field in @('code', 'message')) {
                        if ($detail[$field] -is [string] -and $detail[$field]) { $parts.Add($detail[$field]) }
                    }
                }
            }
        }
    }
    if ($parts.Count -eq 0) { return 'No structured HTTP error was returned' }
    $message = $parts -join ': '
    foreach ($secret in @($Token, $env:AME_STORE_CLIENT_SECRET)) {
        if ($secret) { $message = $message.Replace($secret, '[redacted]') }
    }
    $message = $message -replace '(?i)https?://\S+', '[url redacted]'
    $message = $message -replace '(?i)Bearer\s+\S+', 'Bearer [redacted]'
    $message = $message -replace '[\x00-\x1f\x7f]+', ' '
    return $message.Substring(0, [Math]::Min(1200, $message.Length))
}
