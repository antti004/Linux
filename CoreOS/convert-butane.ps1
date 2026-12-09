
Get-ChildItem -Path . -Filter '*.bu' -File | ForEach-Object {

    $srcFile = $_
    $tarFile = Join-Path $srcFile.DirectoryName "$($srcFile.BaseName).ign"
    Write-Host "Convert: $srcFile"
    
    docker run --rm --volume "./:/pwd" --workdir /pwd quay.io/coreos/butane:release `
        --pretty --strict "/pwd/$($srcFile.Name)" > $tarFile

}
