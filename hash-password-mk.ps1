[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$OutputPath = ".\hash.txt",

    [Parameter(Mandatory = $false)]
    [string]$Method = "sha-512"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Read input as a SecureString so it does not appear in plain text or command history
$secureInput = Read-Host -AsSecureString -Prompt "Enter string to hash"

# Convert SecureString to plain text only for the duration of the command
$bstr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureInput)
try {
    $plainInput = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr)

    # Pipe input into mkpasswd inside the container
    # Adjust flags if your mkpasswd version expects a different method syntax (e.g., -m sha512)
    $hash = $plainInput | docker run --rm -i serversideup/mkpasswd -m $Method

    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($hash)) {
        throw "Failed to generate hash using serversideup/mkpasswd."
    }

    $trimmedHash = $hash.Trim()
    Set-Content -Path $OutputPath -Value $trimmedHash -NoNewline -Encoding UTF8

    Write-Host "Hash saved to '$OutputPath'."
}
finally {
    if ($bstr -ne [IntPtr]::Zero) {
        [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    }
    if ($null -ne $plainInput) {
        $plainInput = $null
    }
}