# 1. Define paths and parameters
$VMName       = "fcos"
$BaseVHDX     = "$PWD\fedora-coreos.vhdx"   # Extracted Hyper-V base image
$DiffVHDX     = "$PWD\$VMName-disk.vhdx"    # Differencing disk (replaces backing_store)
$IgnitionFile = "$PWD\containers.ign"
$SwitchName   = "Default Switch"            # Equivalent to virbr0 NAT bridge

# 2. Create a differencing disk and resize to 20GB (replaces --disk size=20,backing_store=...)
New-VHD -Path $DiffVHDX -ParentPath $BaseVHDX -Differencing | Out-Null
Resize-VHD -Path $DiffVHDX -SizeBytes 20GB

# 3. Create the Generation 2 VM (replaces --name, --vcpus, --ram, --network)
New-VM -Name $VMName `
       -Generation 2 `
       -MemoryStartupBytes 2048MB `
       -VHDPath $DiffVHDX `
       -SwitchName $SwitchName | Out-Null

Set-VMProcessor -VMName $VMName -Count 2

# Disable Secure Boot if using an older FCOS build, or set template for Linux
Set-VMFirmware -VMName $VMName -EnableSecureBoot On -SecureBootTemplate "MicrosoftUEFICertificateAuthority"

# Enable Guest Services (required for KVP Ignition injection)
Enable-VMIntegrationService -VMName $VMName -Name "Guest Service Interface"

# 4. Inject Ignition config via Hyper-V KVP Data Exchange (replaces -fw_cfg)
$IgnitionData = Get-Content -Path $IgnitionFile -Raw
$VM = Get-CimInstance -Namespace "root\virtualization\v2" -ClassName "Msvm_ComputerSystem" -Filter "ElementName='$VMName'"
$KvpService = Get-CimInstance -Namespace "root\virtualization\v2" -ClassName "Msvm_KvpExchangeComponent" | Where-Object { $_.SystemName -eq $VM.Name }

# Build the KVP data item for Ignition
$KvpDataItem = New-CimInstance -Namespace "root\virtualization\v2" -ClassName "Msvm_KvpExchangeDataItem" -ClientOnly -Property @{
    Name   = "ignition.config.data"
    Data   = $IgnitionData
    Source = 0
}

$KvpRaw = (New-CimInstance -Namespace "root\virtualization\v2" -ClassName "Cim_XmlSerializer" -ClientOnly) # Workaround: serialize via CimSerializer
$CimSerializer = [Microsoft.Management.Infrastructure.Serialization.CimSerializer]::Create()
$SerializedKvp = [System.Text.Encoding]::Unicode.GetString($CimSerializer.Serialize($KvpDataItem, [Microsoft.Management.Infrastructure.Serialization.InstanceSerializationOptions]::None))

$MgmtService = Get-CimInstance -Namespace "root\virtualization\v2" -ClassName "Msvm_VirtualSystemManagementService"
Invoke-CimMethod -InputObject $MgmtService -MethodName "AddKvpItems" -Arguments @{
    TargetSystem = $VM
    DataItems    = [string[]]@($SerializedKvp)
} | Out-Null

# 5. Start the VM (replaces --graphics=none; connect later via serial/SSH)
Start-VM -Name $VMName