class psansible {
    static [hashtable]$Config
    static psansible() {
        [psansible]::Config = @{
            root = @{
                dir        = "."
                roles_root = ".\roles"
                inventory  = ".\inventory\inventory.json"
                group_vars = ".\inventory\group_vars.json"
                host_vars  = ".\inventory\host_vars.json"
            }
        }
    }

    static [hashtable]$Inventory = @{}
    static [hashtable]$GroupVars = @{}
    static [hashtable]$HostVars  = @{}

    static [bool]$Initialized = $false
    static [datetime]$InitTime

    static [string] ResolvePath([string]$path) {
        # Resolve relative to project root
        $root = [psansible]::Config["root"]["dir"]

        $combined = Join-Path $root $path

        return (Resolve-Path $combined).Path
    }
    static [void] WriteJsonFile([string]$path, $data) {
        $json = $data | ConvertTo-Json -Depth 20
        Set-Content -Path $path -Value $json
    }
    static [hashtable] converttohashtable($obj) {
        $hash = @{}

        foreach ($prop in $obj.psobject.Properties) {
            $value = $prop.Value

            if ($value -is [System.Management.Automation.PSCustomObject]) {
                $hash[$prop.Name] = [psansible]::converttohashtable($value)
            }
            elseif ($value -is [System.Collections.IEnumerable] -and
                    -not ($value -is [string])) {

                $converted = @()
                foreach ($item in $value) {
                    if ($item -is [System.Management.Automation.PSCustomObject]) {
                        $converted += [psansible]::converttohashtable($item)
                    }
                    else {
                        $converted += $item
                    }
                }
                $hash[$prop.Name] = $converted
            }
            else {
                $hash[$prop.Name] = $value
            }
        }

        return $hash
    }
    static [hashtable] LoadJsonFile([string]$path) {

        if (-not (Test-Path $path)) {
            throw "psansible: config file not found at $path"
        }

        $raw = Get-Content -Path $path -Raw | ConvertFrom-Json
        return [psansible]::converttohashtable($raw)
    }
    static [void] InitializeProjectSkeleton() {

        # Ensure configuration has a valid root directory
        $rootPath = [psansible]::Config["root"]["dir"]

        if (-not (Test-Path $rootPath)) {
            write-host $rootpath
            New-Item -ItemType Directory -Path $rootPath -Force | Out-Null
        }

        # Resolve physical path
        $rootPath = (Resolve-Path $rootPath).Path


        #
        # REQUIRED SUBDIRECTORIES
        #
        $requiredFolders = @("playbooks", "roles", "inventory")

        foreach ($folder in $requiredFolders) {
            $full = Join-Path $rootPath $folder
            if (-not (Test-Path $full)) {
                New-Item -ItemType Directory -Path $full -Force | Out-Null
            }
        }

        #
        # REQUIRED INVENTORY FILES
        #
        $inventoryDir = Join-Path $rootPath "inventory"

        $requiredFiles = @(
            "inventory.json",
            "group_vars.json",
            "host_vars.json"
        )

        foreach ($file in $requiredFiles) {
            $filePath = Join-Path $inventoryDir $file
            if (-not (Test-Path $filePath)) {
                "{}" | Set-Content -Path $filePath
            }
        }
    }
    static hidden [void] EnsureInit() {
        if (-not [psansible]::Initialized) {
            [psansible]::Init()
        }
    }
    static [void] Init() {
        if ([psansible]::Initialized) {
            return
        }

        [psansible]::LoadInventory()
        [psansible]::LoadGroupVars()
        [psansible]::LoadHostVars()

        [psansible]::InitTime    = Get-Date
        [psansible]::Initialized = $true
    }
    static [void] LoadInventory() {
        $root = [psansible]::Config["root"]['dir']
        $rawPath = [psansible]::Config["root"]["inventory"]

        $path    = [psansible]::ResolvePath($rawPath)
        [psansible]::Inventory = [psansible]::LoadJsonFile($path)
    }
    static [void] LoadGroupVars() {
        $rawPath = [psansible]::Config["root"]["group_vars"]
        $path    = [psansible]::ResolvePath($rawPath)
        [psansible]::GroupVars = [psansible]::LoadJsonFile($path)
    }
    static [void] LoadHostVars() {
        $rawPath = [psansible]::Config["root"]["host_vars"]
        $path    = [psansible]::ResolvePath($rawPath)
        [psansible]::HostVars = [psansible]::LoadJsonFile($path)
    }
    static [void] Reload([string]$section) {
        switch ($section) {
            "inventory"   { [psansible]::LoadInventory(); return }
            "group_vars"  { [psansible]::LoadGroupVars(); return }
            "host_vars"   { [psansible]::LoadHostVars(); return }
            default {
                # Full reload
                [psansible]::LoadInventory()
                [psansible]::LoadGroupVars()
                [psansible]::LoadHostVars()
            }
        }
        [psansible]::Initialized = $true
    }
    static [void] AddHost([string]$name, [string[]]$tags) {
        [psansible]::EnsureInit()

        $rawPath = [psansible]::Config["root"]["inventory"]
        $path    = [psansible]::ResolvePath($rawPath)

        $inv  = [psansible]::LoadJsonFile($path)

        if ($inv.ContainsKey($name)) {
            throw "psansible: Host '$name' already exists."
        }

        $inv[$name] = @{ tags = $tags }

        [psansible]::WriteJsonFile($path, $inv)
        [psansible]::Inventory = $inv
    }
    static [bool] HostExists([string]$name) {
        [psansible]::EnsureInit()
        return [psansible]::Inventory.ContainsKey($name)
    }
    static [void] RemoveHost([string]$name) {
        [psansible]::EnsureInit()

        if (-not [psansible]::HostExists($name)) {
            throw "psansible: Host '$name' not found."
        }

        $rawPath = [psansible]::Config["root"]["inventory"]
        $path    = [psansible]::ResolvePath($rawPath)

        $inv = [psansible]::LoadJsonFile($path)

        $inv.Remove($name)

        [psansible]::WriteJsonFile($path, $inv)
        [psansible]::Inventory = $inv
    }
    static [void] UpdateHost([string]$name, [hashtable]$updates) {
        [psansible]::EnsureInit()

        if (-not [psansible]::HostExists($name)) {
            throw "psansible: Host '$name' not found."
        }

        $rawPath = [psansible]::Config["root"]["inventory"]
        $path    = [psansible]::ResolvePath($rawPath)

        $inv = [psansible]::LoadJsonFile($path)
        $hostData = $inv[$name]

        foreach ($key in $updates.Keys) {
            $hostData[$key] = $updates[$key]
        }

        $inv[$name] = $hostData

        [psansible]::WriteJsonFile($path, $inv)
        [psansible]::Inventory = $inv
    }
    static [hashtable] GetHost([string]$name) {
        [psansible]::EnsureInit()
        if ([psansible]::Inventory.ContainsKey($name)) {
            return [psansible]::Inventory[$name]
        }
        return $null
    }
    static [hashtable] GetHosts() {
        [psansible]::EnsureInit()
        return [psansible]::Inventory
    }
    static [hashtable] GetGroupVars() {
        [psansible]::EnsureInit()
        return [psansible]::GroupVars
    }
    static [hashtable]GetGroupVar($name){
        [psansible]::EnsureInit()
        return [psansible]::GroupVars[$name]

    }
    static [hashtable] GetHostVars() {
        [psansible]::EnsureInit()
        return [psansible]::HostVars
    }
    static [bool] GroupVarExists([string]$name) {
        [psansible]::EnsureInit()
        return [psansible]::GroupVars.ContainsKey($name)
    }
    static [void] AddGroupVar([string]$name, [hashtable]$data) {
        [psansible]::EnsureInit()

        if ([psansible]::GroupVarExists($name)) {
            throw "psansible: GroupVar '$name' already exists."
        }

        $rawPath = [psansible]::Config["root"]["group_vars"]
        $path    = [psansible]::ResolvePath($rawPath)

        $gv = [psansible]::LoadJsonFile($path)
        $gv[$name] = $data

        [psansible]::WriteJsonFile($path, $gv)
        [psansible]::GroupVars = $gv
    }
    static [void] UpdateGroupVar([string]$name, [hashtable]$updates) {
        [psansible]::EnsureInit()

        if (-not [psansible]::GroupVarExists($name)) {
            throw "psansible: GroupVar '$name' not found."
        }

        $rawPath = [psansible]::Config["root"]["group_vars"]
        $path    = [psansible]::ResolvePath($rawPath)

        $gv = [psansible]::LoadJsonFile($path)
        $group = $gv[$name]

        foreach ($key in $updates.Keys) {
            $group[$key] = $updates[$key]
        }

        $gv[$name] = $group

        [psansible]::WriteJsonFile($path, $gv)
        [psansible]::GroupVars = $gv
    }
    static [void] RemoveGroupVar([string]$name) {
        [psansible]::EnsureInit()

        if (-not [psansible]::GroupVarExists($name)) {
            throw "psansible: GroupVar '$name' not found."
        }

        $rawPath = [psansible]::Config["root"]["group_vars"]
        $path    = [psansible]::ResolvePath($rawPath)

        $gv = [psansible]::LoadJsonFile($path)
        $gv.Remove($name)

        [psansible]::WriteJsonFile($path, $gv)
        [psansible]::GroupVars = $gv
    }
    static [bool] HostVarExists([string]$name) {
        [psansible]::EnsureInit()
        return [psansible]::HostVars.ContainsKey($name)
    }
    static [void] AddHostVar([string]$name, [hashtable]$data) {
        [psansible]::EnsureInit()

        if ([psansible]::HostVarExists($name)) {
            throw "psansible: HostVar '$name' already exists."
        }

        $rawPath = [psansible]::Config["root"]["host_vars"]
        $path    = [psansible]::ResolvePath($rawPath)

        $hv = [psansible]::LoadJsonFile($path)
        $hv[$name] = $data

        [psansible]::WriteJsonFile($path, $hv)
        [psansible]::HostVars = $hv
    }
    static [void] UpdateHostVar([string]$name, [hashtable]$updates) {
        [psansible]::EnsureInit()

        if (-not [psansible]::HostVarExists($name)) {
            throw "psansible: HostVar '$name' not found."
        }

        $rawPath = [psansible]::Config["root"]["host_vars"]
        $path    = [psansible]::ResolvePath($rawPath)

        $hv = [psansible]::LoadJsonFile($path)
        $hostData = $hv[$name]

        foreach ($key in $updates.Keys) {
            $hostData[$key] = $updates[$key]
        }

        $hv[$name] = $hostData

        [psansible]::WriteJsonFile($path, $hv)
        [psansible]::HostVars = $hv
    }
    static [void] RemoveHostVar([string]$name) {
        [psansible]::EnsureInit()

        if (-not [psansible]::HostVarExists($name)) {
            throw "psansible: HostVar '$name' not found."
        }

        $rawPath = [psansible]::Config["root"]["host_vars"]
        $path    = [psansible]::ResolvePath($rawPath)

        $hv = [psansible]::LoadJsonFile($path)
        $hv.Remove($name)

        [psansible]::WriteJsonFile($path, $hv)
        [psansible]::HostVars = $hv
    }
}
class psrole {
    static [bool] RoleExists([string]$name) {
        $rolesRoot = [psansible]::ResolvePath( [psansible]::Config["root"]["roles_root"] )
        $rolePath  = Join-Path $rolesRoot $name
        return Test-Path $rolePath
    }
    static [string] CreateRole([string]$name) {

        $root = [psansible]::ResolvePath( [psansible]::Config["root"]["roles_root"] )
        $rolePath = Join-Path $root $name

        if ([psrole]::RoleExists($name)) {
            throw "psrole: Role '$name' already exists at path '$rolePath'."
        }

        # --- Create folder structure ---
        New-Item -ItemType Directory -Path $rolePath -Force | Out-Null

        $filesDir = Join-Path $rolePath "files"
        New-Item -ItemType Directory -Path $filesDir -Force | Out-Null

        New-Item -ItemType Directory -Path (Join-Path $rolePath "pwsh") -Force | Out-Null
        New-Item -ItemType Directory -Path (Join-Path $rolePath "pwsh/scripts") -Force | Out-Null
        New-Item -ItemType Directory -Path (Join-Path $rolePath "tasks") -Force | Out-Null


        # --- Create defaults.json ---
        $defaultJson = Join-Path $rolePath "defaults.json"
        if (-not (Test-Path $defaultJson)) {
            "{}" | Set-Content $defaultJson
        }

        # --- Create main.json ---
        $mainJson = Join-Path $rolePath "main.json"
        if (-not (Test-Path $mainJson)) {
            $string = @(
                '{'
                '   "steps":[]'
                '}'
            ) -join "`n"
            $string | Set-Content $mainJson
        }

        # --- Create metadata.json ---
        $metadataJson = Join-Path $rolePath "metadata.json"
        if (-not (Test-Path $metadataJson)) {
            $string = @(
                '{'
                ('   "name": "{0}",' -f $name)
                '   "version": "1.0.0",'
                '   "author": "",'
                '   "description": "",'
                '   "changelog": []'
                '}'
            ) -join "`n"
            $string | Set-Content $metadataJson
        }

        # --- Create empty functions.ps1 ---
        $functionsPs1 = Join-Path $rolePath "pwsh/functions.ps1"
        if (-not (Test-Path $functionsPs1)) {
            "# Add role-specific helper functions here." | Set-Content $functionsPs1
        }

        # --- NEW: Create hash_registry.json inside files/ ---
        $hashRegistry = Join-Path $filesDir "hash_registry.json"
        if (-not (Test-Path $hashRegistry)) {
            "{}" | Set-Content $hashRegistry
        }

        return $rolePath
    }
    static [void] DeleteRole([string]$name) {
        $rolesRoot = [psansible]::ResolvePath( [psansible]::Config["root"]["roles_root"] )
        $rolePath  = Join-Path $rolesRoot $name

        # This is the correct logic
        if (-not [psrole]::RoleExists($name)) {
            throw "psrole: Role '$name' does not exist at path '$rolePath'."
        }

        try {
            Remove-Item -Path $rolePath -Recurse -Force
        }
        catch {
            throw "psrole: Failed to delete role '$name'. $_"
        }
    }
    static [void] UpdateRoleMetadata([string]$roleName, [hashtable]$updates) {

        # Ensure role exists
        $rolesRoot = [psansible]::ResolvePath( [psansible]::Config["root"]["roles_root"] )
        $rolePath  = Join-Path $rolesRoot $roleName

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist at path '$rolePath'."
        }

        # Resolve metadata.json path
        $metaPath = Join-Path $rolePath "metadata.json"

        if (-not (Test-Path $metaPath)) {
            throw "psrole: metadata.json is missing for role '$roleName'."
        }

        # Load metadata
        $metaRaw = Get-Content -Path $metaPath -Raw | ConvertFrom-Json
        $meta = @{}

        # Convert PSCustomObject → Hashtable
        foreach ($prop in $metaRaw.psobject.Properties) {
            $meta[$prop.Name] = $prop.Value
        }

        # Apply updates
        foreach ($key in $updates.Keys) {
            $meta[$key] = $updates[$key]
        }

        # Save updated metadata
        $json = $meta | ConvertTo-Json -Depth 10
        Set-Content -Path $metaPath -Value $json
    }
    static [hashtable] GetRoleMetadata([string]$roleName) {
        $rolesRoot = [psansible]::ResolvePath( [psansible]::Config["root"]["roles_root"] )
        $rolePath  = Join-Path $rolesRoot $roleName

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist at path '$rolePath'."
        }

        $metaPath = Join-Path $rolePath "metadata.json"
        if (-not (Test-Path $metaPath)) {
            throw "psrole: metadata.json missing for role '$roleName'."
        }

        $raw = Get-Content -Path $metaPath -Raw | ConvertFrom-Json
        return [psansible]::converttohashtable($raw)
    }
    static [hashtable] GetRoleMetadataLite([string]$roleName) {

        $meta = [psrole]::GetRoleMetadata($roleName)

        $lite = @{}
        foreach ($key in $meta.Keys) {
            if ($key -ne "changelog") {
                $lite[$key] = $meta[$key]
            }
        }

        return $lite
    }
    static [array] GetRoleChangeLog([string]$roleName) {

        $meta = [psrole]::GetRoleMetadata($roleName)

        if (-not $meta.ContainsKey("changelog")) {
            return @()
        }

        return $meta["changelog"]
    }
    static [void] AddRoleChangeLogEntry(
            [string]$roleName,
            [string]$by,
            [string]$description
        ) {
        $date = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"  

        # Resolve and validate role
        $rolesRoot = [psansible]::ResolvePath([psansible]::Config["root"]["roles_root"])
        $rolePath  = Join-Path $rolesRoot $roleName

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist."
        }

        # metadata.json path
        $metaPath = Join-Path $rolePath "metadata.json"
        if (-not (Test-Path $metaPath)) {
            throw "psrole: metadata.json missing for role '$roleName'."
        }

        # Load metadata
        $raw  = Get-Content $metaPath -Raw | ConvertFrom-Json
        $meta = [psansible]::converttohashtable($raw)

        # Ensure changelog exists
        if (-not $meta.ContainsKey("changelog") -or $null -eq $meta["changelog"]) {
            $meta["changelog"] = @()
        }

        # === AUTO VERSION BUMP LOGIC ===
        $version = $meta["version"]
        $v = $version.Split('.')

        [int]$major = $v[0]
        [int]$minor = $v[1]
        [int]$patch = $v[2]

        # bump patch
        $patch++

        if ($patch -gt 9) {
            $patch = 0
            $minor++
        }

        if ($minor -gt 9) {
            $minor = 0
            $major++
        }

        $meta["version"] = "$major.$minor.$patch"
        # === END VERSION BUMP ===

        # Append changelog entry
        $entry = @{
            by          = $by
            date        = $date
            description = $description
        }

        $meta["changelog"] += $entry

        # Save metadata.json
        $json = $meta | ConvertTo-Json -Depth 20
        Set-Content -Path $metaPath -Value $json
    }
    static [array] GetRoles() {

        $rolesRoot = [psansible]::ResolvePath(
            [psansible]::Config["root"]["roles_root"]
        )

        if (-not (Test-Path $rolesRoot)) {
            throw "psrole: Roles directory not found at '$rolesRoot'."
        }

        $dirs = Get-ChildItem -Path $rolesRoot -Directory

        $results = @()

        foreach ($dir in $dirs) {

            $metaPath = Join-Path $dir.FullName "metadata.json"
            $version = $null

            if (Test-Path $metaPath) {
                try {
                    $raw = Get-Content $metaPath -Raw | ConvertFrom-Json
                    if ($raw.PSObject.Properties.Name -contains "version") {
                        $version = $raw.version
                    }
                } catch {
                    # metadata exists but malformed
                    $version = $null
                }
            }

            $results += [pscustomobject]@{
                name    = $dir.Name
                version = $version
            }
        }

        return $results
    }
    static [string] GetDefaultsPath([string]$roleName) {
        $rolesRoot = [psansible]::ResolvePath([psansible]::Config["root"]["roles_root"])
        return Join-Path (Join-Path $rolesRoot $roleName) "defaults.json"
    }
    static [bool] DefaultsExists([string]$roleName) {
        return Test-Path ([psrole]::GetDefaultsPath($roleName))
    }
    static [hashtable] GetRoleDefaults([string]$roleName) {

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist."
        }

        $path = [psrole]::GetDefaultsPath($roleName)

        if (-not (Test-Path $path)) {
            throw "psrole: defaults.json not found for role '$roleName'."
        }

        $raw = Get-Content -Path $path -Raw | ConvertFrom-Json
        return [psansible]::converttohashtable($raw)
    }
    static [void] AddRoleDefault([string]$roleName, [string]$key, $value) {

        $path = [psrole]::GetDefaultsPath($roleName)

        if (-not (Test-Path $path)) {
            throw "psrole: defaults.json missing for role '$roleName'."
        }

        $defaults = [psrole]::GetRoleDefaults($roleName)

        if ($defaults.ContainsKey($key)) {
            throw "psrole: Default key '$key' already exists for role '$roleName'."
        }

        $defaults[$key] = $value

        ($defaults | ConvertTo-Json -Depth 20) | Set-Content $path
    }
    static [void] UpdateRoleDefault([string]$roleName, [string]$key, $value) {

        $path = [psrole]::GetDefaultsPath($roleName)

        if (-not (Test-Path $path)) {
            throw "psrole: defaults.json missing for role '$roleName'."
        }

        $defaults = [psrole]::GetRoleDefaults($roleName)

        if (-not $defaults.ContainsKey($key)) {
            throw "psrole: Default key '$key' does not exist for role '$roleName'."
        }

        $defaults[$key] = $value

        ($defaults | ConvertTo-Json -Depth 20) | Set-Content $path
    }
    static [void] RemoveRoleDefault([string]$roleName, [string]$key) {

        $path = [psrole]::GetDefaultsPath($roleName)

        if (-not (Test-Path $path)) {
            throw "psrole: defaults.json missing for role '$roleName'."
        }

        $defaults = [psrole]::GetRoleDefaults($roleName)

        if (-not $defaults.ContainsKey($key)) {
            throw "psrole: Default key '$key' not found for role '$roleName'."
        }

        $defaults.Remove($key)

        ($defaults | ConvertTo-Json -Depth 20) | Set-Content $path
    }
    static [array] GetRoleFiles([string]$roleName) {

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist."
        }

        $rolesRoot = [psansible]::ResolvePath([psansible]::Config["root"]["roles_root"])
        $rolePath  = Join-Path $rolesRoot $roleName
        $filesPath = Join-Path $rolePath "files"

        if (-not (Test-Path $filesPath)) {
            throw "psrole: Role '$roleName' has no 'files' directory at '$filesPath'."
        }

        # Get all files recursively
        $items = Get-ChildItem -Path $filesPath -File -Recurse

        $result = @()

        foreach ($item in $items) {
            $result += [pscustomobject]@{
                basename = $item.Name
                fullname = $item.FullName
                modified = $item.LastWriteTime
            }
        }

        return $result
    }
    static [pscustomobject] GetRoleFile([string]$roleName, [string]$basename) {

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist."
        }

        $root = [psansible]::ResolvePath([psansible]::Config["root"]["roles_root"])
        $filesPath = Join-Path (Join-Path $root $roleName) "files"

        if (-not (Test-Path $filesPath)) {
            throw "psrole: Role '$roleName' has no 'files' directory."
        }

        $matches = Get-ChildItem -Path $filesPath -File -Recurse |
                Where-Object { $_.Name -eq $basename }

        if ($matches.Count -eq 0) {
            throw "psrole: File '$basename' not found in role '$roleName'."
        }

        if ($matches.Count -gt 1) {
            throw "psrole: Multiple files named '$basename' found in role '$roleName'."
        }

        $item = $matches[0]

        return [pscustomobject]@{
            basename = $item.Name
            fullname = $item.FullName
            modified = $item.LastWriteTime
        }
    }
    static [void] AddRoleFile(
            [string]$roleName,
            [string]$sourcePath,
            [string]$relativeDest,
            [bool]$clobber = $false
        ) {

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist."
        }

        if (-not (Test-Path $sourcePath)) {
            throw "psrole: Source file '$sourcePath' does not exist."
        }

        $rolesRoot = [psansible]::ResolvePath([psansible]::Config["root"]["roles_root"])
        $rolePath  = Join-Path $rolesRoot $roleName
        $filesPath = Join-Path $rolePath "files"

        $destFull = Join-Path $filesPath $relativeDest
        $destDir  = Split-Path $destFull -Parent

        if (-not (Test-Path $destDir)) {
            New-Item -ItemType Directory -Force -Path $destDir | Out-Null
        }

        if ((Test-Path $destFull) -and (-not $clobber)) {
            throw "psrole: File '$relativeDest' already exists and clobber = false."
        }

        Copy-Item -Path $sourcePath -Destination $destFull -Force:$clobber

        # ---- Update registry entry for this file ----
        $registry = @{}
        $registryPath = Join-Path $filesPath "hash_registry.json"

        if (Test-Path $registryPath) {
            $raw = Get-Content -Path $registryPath -Raw | ConvertFrom-Json
            $registry = [psansible]::converttohashtable($raw)
        }

        # Compute new hash
        $bytes   = [System.IO.File]::ReadAllBytes($destFull)
        $sha     = [System.Security.Cryptography.SHA256]::Create()
        $hashHex = ($sha.ComputeHash($bytes) | ForEach-Object { $_.ToString("x2") }) -join ""

        $relative = $destFull.Substring($filesPath.Length).TrimStart('\','/')

        $registry[$relative] = @{
            datetime_hashed = (Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff")
            hash            = $hashHex
        }

        # Save registry
        ($registry | ConvertTo-Json -Depth 20) | Set-Content $registryPath
    }
    static [void] RemoveRoleFile([string]$roleName, [string]$relativePath) {

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist."
        }

        $rolesRoot = [psansible]::ResolvePath([psansible]::Config["root"]["roles_root"])
        $rolePath  = Join-Path $rolesRoot $roleName
        $filesPath = Join-Path $rolePath "files"
        $fullPath  = Join-Path $filesPath $relativePath

        if (-not (Test-Path $fullPath)) {
            throw "psrole: File '$relativePath' does not exist."
        }

        Remove-Item -Path $fullPath -Force

        # ----- Update registry -----
        $registryPath = Join-Path $filesPath "hash_registry.json"

        if (-not (Test-Path $registryPath)) {
            return  # nothing to update
        }

        $raw = Get-Content -Raw -Path $registryPath | ConvertFrom-Json
        $registry = [psansible]::converttohashtable($raw)

        if ($registry.ContainsKey($relativePath)) {
            $registry.Remove($relativePath)
        }

        ($registry | ConvertTo-Json -Depth 20) | Set-Content $registryPath
    }
    static [hashtable] ComputeRoleFilesHashMap([string]$roleName) {

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist."
        }

        $rolesRoot = [psansible]::ResolvePath([psansible]::Config["root"]["roles_root"])
        $rolePath  = Join-Path $rolesRoot $roleName
        $filesPath = Join-Path $rolePath "files"

        if (-not (Test-Path $filesPath)) {
            throw "psrole: Role '$roleName' has no 'files' directory."
        }

        # Collect files EXCEPT registry
        $files = Get-ChildItem -Path $filesPath -File -Recurse |
                Where-Object { $_.Name -ne "hash_registry.json" }

        $result    = @{}
        $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"

        foreach ($file in $files) {

            # Compute relative path inside /files
            $relative = $file.FullName.Substring($filesPath.Length).TrimStart('\','/')

            # Compute SHA256 content hash
            $bytes   = [System.IO.File]::ReadAllBytes($file.FullName)
            $sha     = [System.Security.Cryptography.SHA256]::Create()
            $hashRaw = $sha.ComputeHash($bytes)
            $hashHex = ($hashRaw | ForEach-Object { $_.ToString("x2") }) -join ""

            # Use relative path as key (CORRECT DESIGN)
            $result[$relative] = @{
                datetime_hashed = $timestamp
                hash            = $hashHex
            }
        }

        return $result
    }
    static [hashtable] GetRoleHashRegistry([string]$roleName) {

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist."
        }

        $rolesRoot = [psansible]::ResolvePath([psansible]::Config["root"]["roles_root"])
        $rolePath  = Join-Path $rolesRoot $roleName
        $filesPath = Join-Path $rolePath "files"

        if (-not (Test-Path $filesPath)) {
            throw "psrole: Role '$roleName' has no 'files' directory."
        }

        $registryPath = Join-Path $filesPath "hash_registry.json"

        if (-not (Test-Path $registryPath)) {
            throw "psrole: No hash registry found at '$registryPath'."
        }

        # Load JSON
        $raw = Get-Content -Path $registryPath -Raw | ConvertFrom-Json

        # Convert PSCustomObject → Hashtable for consistency
        $hash = [psansible]::converttohashtable($raw)

        return $hash
    }
    static [void] WriteRoleHashRegistry([string]$roleName) {

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist."
        }

        $rolesRoot = [psansible]::ResolvePath([psansible]::Config["root"]["roles_root"])
        $rolePath  = Join-Path $rolesRoot $roleName
        $filesPath = Join-Path $rolePath "files"

        if (-not (Test-Path $filesPath)) {
            throw "psrole: Role '$roleName' has no 'files' directory."
        }

        # Compute hash map (pure)
        $hashMap = [psrole]::ComputeRoleFilesHashMap($roleName)

        # Write registry file
        $registryPath = Join-Path $filesPath "hash_registry.json"
        ($hashMap | ConvertTo-Json -Depth 20) | Set-Content $registryPath
    }
    static [hashtable] CompareRoleRegistry([string]$roleName) {

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist."
        }

        # Load stored registry (if missing, treat as empty)
        $stored = @{}
        try {
            $stored = [psrole]::GetRoleHashRegistry($roleName)
        }
        catch {
            # registry missing → treat as empty registry
            $stored = @{}
        }

        # Compute current filesystem hash map (pure)
        $current = [psrole]::ComputeRoleFilesHashMap($roleName)

        # Results
        $result = @{
            added     = @()
            removed   = @()
            modified  = @()
            unchanged = @()
        }

        # Keys
        $storedKeys  = $stored.Keys
        $currentKeys = $current.Keys

        # ---- Added (exists now, not before) ----
        foreach ($key in $currentKeys) {
            if (-not $storedKeys.Contains($key)) {
                $result.added += $key
            }
        }

        # ---- Removed (existed before, gone now) ----
        foreach ($key in $storedKeys) {
            if (-not $currentKeys.Contains($key)) {
                $result.removed += $key
            }
        }

        # ---- Modified & Unchanged ----
        foreach ($key in $currentKeys) {

            if ($storedKeys.Contains($key)) {

                $oldHash = $stored[$key]["hash"]
                $newHash = $current[$key]["hash"]

                if ($oldHash -ne $newHash) {
                    $result.modified += $key
                }
                else {
                    $result.unchanged += $key
                }
            }
        }

        return $result
    }
    static [void] SyncRoleHashRegistry([string]$roleName) {

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist."
        }

        $diff = [psrole]::CompareRoleRegistry($roleName)

        $changed =
            $diff.added.Count     -gt 0 -or
            $diff.removed.Count   -gt 0 -or
            $diff.modified.Count  -gt 0

        if (-not $changed) {
            return  # nothing to sync
        }

        # Compute new map and write registry
        [psrole]::WriteRoleHashRegistry($roleName)
    }
    static [void] SignRoleRegistry(
        [string]$roleName,
        [string]$privateKeyPath
        ) {

            if (-not [psrole]::RoleExists($roleName)) {
                throw "psrole: Role '$roleName' does not exist."
            }

            if (-not (Test-Path $privateKeyPath)) {
                throw "psrole: Private key not found: $privateKeyPath"
            }

            $rolesRoot = [psansible]::ResolvePath([psansible]::Config["root"]["roles_root"])
            $rolePath  = Join-Path $rolesRoot $roleName
            $filesPath = Join-Path $rolePath "files"

            $registryPath = Join-Path $filesPath "hash_registry.json"
            if (-not (Test-Path $registryPath)) {
                throw "psrole: No hash_registry.json found to sign."
            }

            $data = [System.IO.File]::ReadAllBytes($registryPath)

            # Load RSA private key
            $privateKeyText = Get-Content -Raw -Path $privateKeyPath
            $rsa = [System.Security.Cryptography.RSA]::Create()
            $rsa.ImportFromPem($privateKeyText)

            # Compute signature
            $signature = $rsa.SignData($data, [System.Security.Cryptography.HashAlgorithmName]::SHA256, [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)

            # Save signature as Base64
            $signaturePath = Join-Path $filesPath "hash_registry.sig"
        [System.IO.File]::WriteAllText($signaturePath, [Convert]::ToBase64String($signature))
    }
    static [bool] VerifyRoleRegistry(
            [string]$roleName,
            [string]$publicKeyPath
        ) {

        if (-not [psrole]::RoleExists($roleName)) {
            throw "psrole: Role '$roleName' does not exist."
        }

        if (-not (Test-Path $publicKeyPath)) {
            throw "psrole: Public key not found: $publicKeyPath"
        }

        $rolesRoot = [psansible]::ResolvePath([psansible]::Config["root"]["roles_root"])
        $rolePath  = Join-Path $rolesRoot $roleName
        $filesPath = Join-Path $rolePath "files"

        $registryPath  = Join-Path $filesPath "hash_registry.json"
        $signaturePath = Join-Path $filesPath "hash_registry.sig"

        # FIXED SECTION
        if (-not ((Test-Path $registryPath) -and (Test-Path $signaturePath))) {
            throw "psrole: Registry or signature missing."
        }

        $data = [System.IO.File]::ReadAllBytes($registryPath)
        $sig  = [Convert]::FromBase64String((Get-Content -Raw $signaturePath))

        # Load public key
        $publicKeyText = Get-Content -Raw -Path $publicKeyPath
        $rsa = [System.Security.Cryptography.RSA]::Create()
        $rsa.ImportFromPem($publicKeyText)

        # Validate signature
        return $rsa.VerifyData(
            $data,
            $sig,
            [System.Security.Cryptography.HashAlgorithmName]::SHA256,
            [System.Security.Cryptography.RSASignaturePadding]::Pkcs1
        )
    }
    static [hashtable] GenerateTestSigningKeys([string]$outputDir) {
        # Ensure output directory exists
        if (-not (Test-Path $outputDir)) {
            New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
        }
        # Create a new RSA keypair (4096 bit)
        $rsa = [System.Security.Cryptography.RSA]::Create(4096)
        # Export private key in PEM format
        $privatePem = $rsa.ExportRSAPrivateKeyPem()
        $privatePath = Join-Path $outputDir "private.pem"
        Set-Content -Path $privatePath -Value $privatePem
        # Export public key in PEM format
        $publicPem = $rsa.ExportRSAPublicKeyPem()
        $publicPath = Join-Path $outputDir "public.pem"
        Set-Content -Path $publicPath -Value $publicPem
        # Return result as hashtable
        return @{
            private_key = $privatePath
            public_key  = $publicPath
        }
    }
}

class psaprovider{
    # TODO: method to get providers
    # TODO: method to get a single provider
    # TODO: method to add a provider
    # TODO: method to remove a provider
    # TODO: method to create a provider
}
class psatask{
    # TODO: method to get a task
    # TODO: method to validate a task is created properly
    # TODO: method to check is a task exists or not
    # TODO: method for updating a task
    # TODO: method adding a task
    # TODO: method to delete a task
}
class psaplaybook{
    # TODO: method to check if a playbook exist
    # TODO: method to get all playbooks
    # TODO: method to get a single playbook
    # TODO: method to add a playbook
    # TODO: method to remove a playbook
    # TODO method to run a playbook
}
