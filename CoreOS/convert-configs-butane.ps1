
Get-ChildItem -Path . -Filter './configs/*.bu' -File | ForEach-Object {

    $srcFile = $_
    $tarFile = Join-Path $srcFile.DirectoryName "$($srcFile.BaseName).ign"
    Write-Host "Source: $srcFile" -ForegroundColor Yellow
    Write-Host "Target: $tarFile" -ForegroundColor Yellow
    docker run --rm --volume "./configs:/pwd" --workdir /pwd quay.io/coreos/butane:release `
        --pretty --strict "/pwd/$($srcFile.Name)" > $tarFile

}
