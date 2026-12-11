

$localFile = if ($args.Count -eq 1) { $args[0] } else { "./configuration.nix" }
$remoteHost = "192.168.2.102"
$user = "nixos"
$remotePath = "~/"

Write-Host "Copying $localFile to $user@$($remoteHost):$remotePath"
scp $localFile $user@$($remoteHost):$remotePath

$remoteFile = [System.IO.Path]::GetFileName($localFile)
ssh "$user@$remoteHost" "sudo sh $remotePath$remoteFile"
