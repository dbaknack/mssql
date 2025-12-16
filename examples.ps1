# ------------------------------------------------------------------------------
# ------------------------------------------------------------------------------

# this is to initalize the working directory
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psainventory -get 'hosts'
    psainventory -get 'host' -name 'sql01'
remove-module psansible

# this is to get hosts from the inventory
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansibXle' -init
    
    psainventory -add 'host' -name 'dc01' -tags @('dev.local','windows','windows-2016','domain-controller')
    psainventory -add 'host' -name 'dc02' -tags @('dev.local','windows','windows-2016','domain-controller')
    psainventory -add 'host' -name 'sql01' -tags @('dev.local','windows','windows-2016','mssql','mssql-2016')
    psainventory -add 'host' -name 'sql02' -tags @('dev.local','windows','windows-2016','mssql','mssql-2016')
    psainventory -add 'host' -name 'sql03' -tags @('dev.local','windows','windows-2016','mssql','mssql-2016')
remove-module psansible

# this is how to update a inventory item
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psainventory -update 'host' -name 'sql01' -tags @('test4','test5')
    psainventory -update 'host' -name 'sql03' -tags @('')
remove-module psansible

# this is how to remove an item from the inventory
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psainventory -remove 'host' -name 'sql01'
remove-module psansible

# this is how to get group_vars
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psainventory -get 'group_vars'
    psainventory -get 'group_var' -name 'test_groupvar3'
remove-module psansible

# this is how to add group_vars
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psainventory -add 'group_vars' -name 'all' -vars @{}
    psainventory -add 'group_vars' -name 'dev.local' -vars @{domain_name = "dev.local"}
    psainventory -add 'group_vars' -name 'windows' -vars @{
        connection_protocol = "winrm"
        connection_port = 5689
        working_directory = "c:\temp"
    }
remove-module psansible

# this us how to remove group vars
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psainventory -remove 'group_var' -name 'windows'
remove-module psansible

# this is how to update
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psainventory -update 'group_vars' -name 'test_groupvar3' -vars @{
        somethi = 3
        something = 2
    }
remove-module psansible

# this is how to add a set of host_vars
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psainventory -add 'host_vars' -name 'sql01' -vars @{
        instance_name = "dev01"
        listener_name = "devls01"
    }
    psainventory -add 'host_vars' -name 'sql02' -vars @{
        instance_name = "dev01"
        listener_name = "devls01"
    }
    psainventory -add 'host_vars' -name 'sql03' -vars @{
        instance_name = "dev01"
        listener_name = "devls01"
    }
remove-module psansible

# this is how to update a set of host_vars
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psainventory -update 'host_vars' -name 'sql03' -vars @{
        sql_instance_name = "new-instancename"
        dummy = 'unknown'
    }
remove-module psansible

# this is how to remove a set of host_vars
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psainventory -remove 'host_vars' -name 'sql03'
remove-module psansible

# ------------------------------------------------------------------------------
# ------------------------------------------------------------------------------

import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psarole -get 'roles'-name 
remove-module psansible

# use this to make a new role
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psarole -add role -name "stig-mssql.instance.2016"
remove-module psansible


# use this to delete role
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psarole -remove 'role' -name 'stig-mssql.instance.2022'
remove-module psansible

# use this to get the metadata of a role
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psarole -get 'role' -name "stig-mssql.instance.2022" -metadata
remove-module psansible

# use this to update the metadata of a role
import-module '~/localrepo/psansible'
    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psarole -update role -name "stig-mssql.instance.2016" -metadata -value @{
        author = "abraham hernandez"
        description = 'role for doing a stig check against mssql 2016 instances'
    }
remove-module psansible

[psrole]::GetRoleMetadataLite("stig-mssql.instance.2016")
[psrole]::AddRoleChangeLogEntry("stig-mssql.instance.2022", "this is new", "Fix stuff")
[psrole]::GetRoleChangeLog("stig-mssql.instance.2022")


[psrole]::GetRoleDefaults("stig-mssql.instance.2022")
[psrole]::UpdateRoleDefault("stig-mssql.instance.2022", "audit_level", "medium")
[psrole]::RemoveRoleDefault("stig-mssql.instance.2022", "audit_level")

[psrole]::AddRoleFile(
    "stig-mssql.instance.2022",
    "/Users/alexhernandez/LocalRepo/ps-ansible/test.ps1",
    "something/files.ps1",
    $true   # clobber
)
[psrole]::GetRoleFiles("stig-mssql.instance.2022")

[psrole]::RemoveRoleFile("stig-mssql.instance.2022", "something/files.ps1")

[psrole]::ComputeRoleFilesHashMap("stig-mssql.instance.2022")
[psrole]::WriteRoleHashRegistry("stig-mssql.instance.2022")
[psrole]::CompareRoleRegistry("stig-mssql.instance.2022")
[psrole]::GetRoleHashRegistry("stig-mssql.instance.2022")


$keys = [psrole]::GenerateTestSigningKeys("~/localrepo/ps-ansible")

[psrole]::SignRoleRegistry("stig-mssql.instance.2022",$keys.private_key)

[psrole]::CompareRoleRegistry("stig-mssql.instance.2022")

[psrole]::VerifyRoleRegistry("stig-mssql.instance.2022", $keys.public_key)


[psansible]::Config["root"]["dir"] = "~/LocalRepo/psansible"
[psansible]::Config['root']
[psansible]::InitializeProjectSkeleton()


VerifyRoleRegistry -role_name "stig-mssql.instance.2022" -public_key '~/localrepo/ps-ansible/public.pem'


    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psainventory -get 'group_vars'
    psainventory -get 'host_vars'
    psarole -get 'defaults' -name "stig-mssql.instance.2016" 

function Select-InventoryHost {
    [CmdletBinding()]
    param (
        [string[]]$Hosts,
        [string[]]$Tags,

        [Parameter(Mandatory)]
        [hashtable]$Inventory
    )

    $selected = New-Object System.Collections.Generic.HashSet[string]

    # 1. Explicit hosts
    if ($Hosts) {
        foreach ($myhost in $Hosts) {
            if (-not $Inventory.ContainsKey($myhost)) {
                throw "Host '$myhost' not found in inventory"
            }
            $null = $selected.Add($myhost)
        }
    }

    # 2. Tag-based selection
    if ($Tags) {
        foreach ($hostName in $Inventory.Keys) {
            $hostTags = $Inventory[$hostName].tags
            if (-not $hostTags) { continue }

            # AND semantics: host must contain ALL requested tags
            if (@($Tags | Where-Object { $_ -notin $hostTags }).Count -eq 0) {
                $null = $selected.Add($hostName)
            }
        }
    }

    return $selected
}


Select-InventoryHost `
    -Hosts @('dc01','dc02') `
    -Tags @('mssql') `
    -Inventory (psainventory -get 'hosts')





    import-module '~/localrepo/psansible'

    psansible -set 'dir' -to '~/localrepo/psansible' -init

    psainventory -add 'host' -name 'dc01'   -tags   @('dev.local','windows','windows-2016','domain-controller')
    psainventory -add 'host' -name 'dc02'   -tags   @('dev.local','windows','windows-2016','domain-controller')
    psainventory -add 'host' -name 'sql01'  -tags   @('dev.local','windows','windows-2016','mssql','mssql-2016')
    psainventory -add 'host' -name 'sql02'  -tags   @('dev.local','windows','windows-2016','mssql','mssql-2016')
    psainventory -add 'host' -name 'sql03'  -tags   @('dev.local','windows','windows-2016','mssql','mssql-2016')

    psainventory -add 'group_vars' -name 'all'          -vars @{}
    psainventory -add 'group_vars' -name 'dev.local'    -vars @{domain_name = "dev.local"}
    psainventory -add 'group_vars' -name 'windows'      -vars @{connection_protocol = "winrm";connection_port = 5689}

    psainventory -add 'host_vars' -name 'sql01' -vars @{instance_name = "dev01";listener_name = "devls01"}
    psainventory -add 'host_vars' -name 'sql02' -vars @{instance_name = "dev01";listener_name = "devls01"}
    psainventory -add 'host_vars' -name 'sql03' -vars @{instance_name = "dev01";listener_name = "devls01"}

    psarole -add    role -name "stig-mssql.instance.2016"
    psarole -update role -name "stig-mssql.instance.2016" -metadata -value @{
        author      = "abraham hernandez"
        description = 'role for doing a stig check against mssql 2016 instances'
    }

    psarole -add 'defaults' -name "stig-mssql.instance.2016" -value @{"working_directory" = "{{group_vars:windows:working_directory}}\stig-mssql.instance.2016"}

    psansible -set 'dir' -to '~/localrepo/psansible' -init
    psainventory -get 'group_vars'
    psainventory -get 'host_vars'
    psarole -get 'defaults' -name "stig-mssql.instance.2016" 
