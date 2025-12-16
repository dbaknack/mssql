
function psansible{
    [CmdletBinding(supportsshouldprocess, defaultparametersetname="default")]
    param(
        [Parameter(parametersetname = "config")][switch]$config,
        [Parameter(parametersetname = "config")][psobject]$list = $null,
        [Parameter(parametersetname = "set")][ValidateNotNullOrEmpty()][string]$set,
        [Parameter(parametersetname = "set")][ValidateNotNullOrEmpty()][string]$to,
        [Parameter(parametersetname = "set")][switch]$init,
        [Parameter(parametersetname = "create")][ValidateNotNullOrEmpty()][string]$create,
        [Parameter(parametersetname = "create")][ValidateNotNullOrEmpty()][string]$name
    )
    $erroractionpreference = "stop"

    $paramset = $PSCmdlet.parametersetname
    write-host "using paramset: $paramset" -magenta

    switch($paramset){
        'config'{
            if($null -eq $list){
                return [psansible]::config
            }
            if($list){
                switch($list){
                    'all'{
                        [psansible]::config.keys | foreach-object{
                            $key = $_
                            [psansible]::config[$key]
                        }
                    }
                    default{
                        $keys = [psansible]::config.keys
                        $list | foreach-object{
                            if($keys -contains $_){
                                [psansible]::config[$_]
                            }
                        }
                    }
                }

            }
        }
        'set'{
            switch($set){
                'dir'{
                    [psansible]::config['root'][$set] = $to 
                    if($init){
                        [psansible]::InitializeProjectSkeleton()
                        Write-Host "psansible root.dir $to initalized" -f green
                    }
                }
                default {
                    write-host "not sure what you are trying to set. try running -list 'all'" -f yellow
                }
            }
        }
        'create'{
            switch($create){
                'role'{
                    [psrole]::CreateRole($name)
                }
            }
        }
        default{
            'TODO: what to do when default set used?'
        }
    }
}
function psainventory{
    [CmdletBinding(supportsshouldprocess, defaultparametersetname="default")]
    param(
        [parameter(parametersetname = "get")][string]$get,

        [parameter(parametersetname = "add")][string]$add,

        [parameter(parametersetname = "update")]
        [parameter(parametersetname = "add")][hashtable]$vars = @{},

        [parameter(parametersetname = "add")]
        [parameter(parametersetname = "update")][string[]]$tags = $null,

        [parameter(parametersetname = "remove")][string]$remove,

        [parameter(parametersetname = "update")][string]$update,
        [parameter(parametersetname = "add")]
        [parameter(parametersetname = "remove")]
        [parameter(parametersetname = "update")]
        [parameter(parametersetname = "get")][validatenotnullorempty()][psobject]$name
    )

    $erroractionpreference = "stop"

    $paramset = $PSCmdlet.parametersetname ; write-host "using paramset: $paramset" -f magenta
    switch($paramset){
        'get'{
            switch($get){
                'hosts'{
                    [psansible]::GetHosts()
                    break
                }
                'host'{
                    [psansible]::GetHost($name)
                    break
                }
                'group_vars'{
                    write-host 'getting group_vars'
                    [psansible]::GetGroupVars()
                    break
                }
                'group_var'{
                    if(([psansible]::GetGroupVars().keys) -contains $name){
                        [psansible]::GetGroupVar($name)
                    }else{
                        $msg = "group_var '$name' does not exists in group"
                        write-error $msg
                        break
                    }
                }
                'host_vars'{
                    [psansible]::GetHostVars()
                }
                default{
                    'TODO: what to do when get is default?'
                }
            }
        }
        'add'{
            switch($add){
                'host'{
                    [psansible]::AddHost($name,$tags)
                    $msg = "host '{0}' added to inventory" -f $name
                    write-host $msg -f green
                    break
                }
                'group_vars'{
                    $msg = "group_vars '{0}' added" -f $name
                    write-host $msg -f green
                    [psansible]::AddGroupVar($name,$vars)
                    break
                }
                'host_vars'{
                    $msg = "host_vars '{0}' added" -f $name
                    write-host $msg -f green
                    [psansible]::AddHostVar($name,$vars)
                    break
                }
                default{
                    write-host 'TODO: what to do when default?'
                }
            }
        }
        'remove'{
            switch($remove){
                'host'{
                    [psansible]::RemoveHost($name)
                    $msg = "host '$name' removed from inventory"
                    write-host $msg -f green
                    break
                }
                'group_var'{
                    [psansible]::RemoveGroupVar($name)
                    $msg = "host '$name' removed from group_var"
                    write-host $msg -f green
                }
                'host_vars'{
                    [psansible]::RemoveHostVar($name)
                    $msg = "host '$name' removed from host_vars"
                    write-host $msg -f green
                }
                default{
                    write-host 'TODO: what do do when defaul is used'
                }
            }
        }
        'update'{
            switch($update){
                'host'{
                    [psansible]::UpdateHost($name, @{ tags = $tags })
                    $msg = "host '$name' from inventory, updated"
                    write-host $msg -f green
                    break
                }
                'group_vars'{
                    [psansible]::UpdateGroupVar($name,$vars)
                }
                'host_vars'{
                    [psansible]::UpdateHostVar($name,$vars)
                }
                default{
                    write-host 'TODO: what do do when defaul is used'
                }
            }
        }
        default{
            'TODO: what to do when default set used?'
        }
    }
}
function psarole{
    [CmdletBinding(supportsshouldprocess, defaultparametersetname="default")]
    param(
        [parameter(parametersetname = "get")][string]$get,

        [parameter(parametersetname = "update")]
        [parameter(parametersetname = "get")][switch]$metadata,

        [parameter(parametersetname = "update")]
        [parameter(parametersetname = "add")][hashtable]$value = @{},

        [parameter(parametersetname = "add")][string]$add,

        [parameter(parametersetname = "update")]
        [parameter(parametersetname = "add")][hashtable]$vars = @{},

        [parameter(parametersetname = "add")]
        [parameter(parametersetname = "update")][string[]]$tags = $null,

        [parameter(parametersetname = "remove")][string]$remove,

        [parameter(parametersetname = "update")][string]$update,
        [parameter(parametersetname = "add")]
        [parameter(parametersetname = "remove")]
        [parameter(parametersetname = "update")]
        [parameter(parametersetname = "get")][validatenotnullorempty()][psobject]$name
    )

    $erroractionpreference = "stop"

    $paramset = $PSCmdlet.parametersetname ; write-host "using paramset: $paramset" -f magenta

    switch($paramset){
        'get'{
            switch($get){
                'roles'{
                    $roles = [psrole]::GetRoles()
                    write-host "total roles returned ($($roles.count))" -f green
                    return $roles
                    break
                }
                'role'{
                    if($metadata){
                        [psrole]::GetRoleMetadata($name)
                        break
                    }
                    break
                }
                'defaults'{
                        return [psrole]::GetRoleDefaults($name)
                }
                default{
                    'TODO: what to do when get is default?'
                }
            }
        }
        'add'{
            switch($add){
                'role'{
                    [psrole]::CreateRole($name)
                    break
                }
                'defaults'{
                    [psrole]::AddRoleDefault($name,$value.keys,$value.values)
                }
                default{
                    write-host 'TODO: what to do when default?'
                }
            }
        }
        'remove'{
            switch($remove){
                'role'{
                    [psrole]::DeleteRole($name)
                    $msg = "host '$name' removed from inventory"
                    write-host $msg -f green
                    break
                }
                default{
                    write-host 'TODO: what do do when defaul is used'
                }
            }
        }
        'update'{
            switch($update){
                'role'{
                    [psrole]::UpdateRoleMetadata($name,$value)
                    break
                }
                default{
                    write-host 'TODO: what do do when defaul is used'
                }
            }
        }
        default{
            'TODO: what to do when default set used?'
        }
    }
}
set-alias -name 'psar' -Value 'psarole'
