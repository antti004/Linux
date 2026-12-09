

$localFile = if ($args.Count -eq 1) { $args[0] } else { "./minimal-3.sh" }
$remoteHost = "192.168.2.144"
$user = "root"
$remotePath = "~/"

Write-Host "Copying $localFile to $user@$($remoteHost):$remotePath"
scp $localFile $user@$($remoteHost):$remotePath