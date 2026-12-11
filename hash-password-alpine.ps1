$sec = Read-Host -AsSecureString -Prompt "Password"
$bstr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)


#docker run --rm -it serversideup/mkpasswd

try {
    $pw = [System.Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
    $pw | docker run --rm -i alpine sh -c 'apk add --no-cache openssl >/dev/null && openssl passwd -6 -stdin' | Out-File -FilePath .\hash.txt -Encoding ascii -NoNewline
    "`n" | Add-Content -Path .\hash.txt -NoNewline
} finally {
    if ($bstr -ne [IntPtr]::Zero) {
        [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
    }
    Remove-Variable -Name pw, sec, bstr -ErrorAction SilentlyContinue
}


