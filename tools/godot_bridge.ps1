param(
    [Parameter(Position = 0)]
    [ValidateSet("GET", "POST")]
    [string]$Method = "GET",

    [Parameter(Position = 1)]
    [string]$Endpoint = "/status",

    [Parameter(Position = 2)]
    [string]$Body = "",

    [int]$Port = 17707,

    [string]$OutFile = ""
)

$ErrorActionPreference = "Stop"

if (-not $Endpoint.StartsWith("/")) {
    $Endpoint = "/" + $Endpoint
}

$uri = "http://127.0.0.1:$Port$Endpoint"

try {
    if ($OutFile -ne "") {
        Invoke-WebRequest -Uri $uri -Method $Method -OutFile $OutFile | Out-Null
        Write-Output "Saved response to $OutFile"
        exit 0
    }

    if ($Method -eq "GET") {
        $resp = Invoke-RestMethod -Uri $uri -Method Get
    } else {
        if ([string]::IsNullOrWhiteSpace($Body)) {
            $Body = "{}"
        }
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Body)
        $resp = Invoke-RestMethod -Uri $uri -Method Post -ContentType "application/json; charset=utf-8" -Body $bytes
    }

    $resp | ConvertTo-Json -Depth 12
}
catch {
    if ($_.Exception.Response) {
        $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
        $errBody = $reader.ReadToEnd()
        Write-Error "HTTP Error: $errBody"
    } else {
        Write-Error $_.Exception.Message
    }
    exit 1
}
