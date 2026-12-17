# Generates offsets/amongus_offsets.hpp and offsets/amongus_offsets.json from dump/dump.cs.
# Windows PowerShell 5.1+. No external dependencies.
param(
    [string]$DumpPath = (Join-Path $PSScriptRoot '..\dump\dump.cs'),
    [string]$OutDir   = (Join-Path $PSScriptRoot '..\offsets')
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path $DumpPath)) { throw "dump.cs not found: $DumpPath" }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# Classes to extract: all fields, plus the listed methods (missing ones are reported).
$wanted = [ordered]@{
    'GameData'                        = @()
    'NetworkedPlayerInfo'             = @()
    'NetworkedPlayerInfo.PlayerOutfit'= @()
    'NetworkedPlayerInfo.TaskInfo'    = @()
    'PlayerControl'                   = @('MurderPlayer','RpcMurderPlayer','RpcSetRole',
                                           'CmdReportDeadBody','RpcCompleteTask','RpcShapeshift','RpcVanish',
                                           'RpcProtectPlayer','RpcPlayAnimation')
    'RoleBehaviour'                   = @()
    'RoleManager'                     = @()
    'MeetingHud'                      = @('CastVote','CmdCastVote','RpcClose','ForceSkipAll')
    'PlayerVoteArea'                  = @()
    'ShipStatus'                      = @('RpcCloseDoorsOfType','RpcUpdateSystem')
    'InnerNetClient'                  = @()
    'AmongUsClient'                   = @()
    'HudManager'                      = @()
    'PlayerPhysics'                   = @()
    'CustomNetworkTransform'          = @('RpcSnapTo','SnapTo')
    'Vent'                            = @()
    'DeadBody'                        = @()
}

$wantedEnums = @('RoleTypes','RoleTeamTypes','SystemTypes','InnerNetClient.GameStates')

$typeHeader = [regex]'^(?:public|internal|private|protected)\s+(?:(?:static|sealed|abstract|partial)\s+)*(class|struct|enum)\s+([A-Za-z0-9_.]+)\b[^/]*//\s*TypeDefIndex:\s*(\d+)\s*$'
$fieldRx    = [regex]'^\t(?:public|private|protected|internal)\s+(?<decl>[^;]+);\s*//\s*0x(?<off>[0-9A-Fa-f]+)\s*$'
$methodRx   = [regex]'^\t// RVA: 0x(?<rva>[0-9A-Fa-f]+) Offset: 0x(?<off>[0-9A-Fa-f]+) VA: 0x(?<va>[0-9A-Fa-f]+)(?:\s+Slot:\s*\d+)?\s*$'
$enumRx     = [regex]'^\tpublic const (?<type>[A-Za-z0-9_.<>]+) (?<name>[A-Za-z_][A-Za-z0-9_]*) = (?<val>-?\d+);\s*$'

$types   = @{}
$enums   = @{}
$missing = New-Object System.Collections.Generic.List[string]

$cur = $null
$lastNs = ''
$pending = $null
$reader = New-Object System.IO.StreamReader($DumpPath, [System.Text.Encoding]::UTF8)

function Close-Current {
    if ($null -eq $cur) { return }
    if ($cur.Kind -eq 'enum') {
        if ($cur.Enum.Count -gt 0) { $script:enums[$cur.Name] = $cur }
    } else {
        $script:types[$cur.Name] = $cur
    }
}

while ($null -ne ($line = $reader.ReadLine())) {
    if ($line -match '^// Namespace: (.*)$') { $lastNs = $Matches[1].Trim(); continue }

    $h = $typeHeader.Match($line)
    if ($h.Success) {
        Close-Current
        $name = $h.Groups[2].Value
        if ($wanted.Contains($name) -or ($wantedEnums -contains $name)) {
            $cur = [pscustomobject]@{
                Name = $name; Kind = $h.Groups[1].Value; Namespace = $lastNs
                Tdi = [int]$h.Groups[3].Value; Fields = @(); Methods = @(); Enum = @()
            }
        } else { $cur = $null }
        $pending = $null
        continue
    }

    if ($null -eq $cur) { continue }

    $f = $fieldRx.Match($line)
    if ($f.Success -and $cur.Kind -ne 'enum') {
        $decl   = $f.Groups['decl'].Value.Trim()
        $tokens = $decl -split '\s+'
        $name   = $tokens[-1]
        $static = $tokens -contains 'static'
        $typeTk = $tokens[0..($tokens.Length - 2)] | Where-Object { $_ -notin @('static','readonly','const','volatile') }
        $cur.Fields += [pscustomobject]@{
            Name = $name; Type = ($typeTk -join ' '); Static = $static
            Offset = '0x' + $f.Groups['off'].Value.ToUpperInvariant()
        }
        continue
    }

    $m = $methodRx.Match($line)
    if ($m.Success) {
        $pending = [pscustomobject]@{
            Rva = '0x' + $m.Groups['rva'].Value.ToUpperInvariant()
            Off = '0x' + $m.Groups['off'].Value.ToUpperInvariant()
            Va  = '0x' + $m.Groups['va'].Value.ToUpperInvariant()
        }
        continue
    }

    if ($null -ne $pending) {
        $sig = $line.Trim()
        if ($sig.StartsWith('[')) { continue }              # attribute line, keep waiting
        $nm = [regex]::Match($sig, '([A-Za-z_][A-Za-z0-9_]*)\s*\(')
        if ($nm.Success) {
            $mname = $nm.Groups[1].Value
            if ($wanted[$cur.Name] -contains $mname) {
                $cur.Methods += [pscustomobject]@{
                    Name = $mname; Signature = $sig
                    Rva = $pending.Rva; Offset = $pending.Off; Va = $pending.Va
                }
            }
        }
        $pending = $null
        continue
    }

    $e = $enumRx.Match($line)
    if ($e.Success -and $cur.Kind -eq 'enum') {
        $cur.Enum += [pscustomobject]@{ Name = $e.Groups['name'].Value; Value = [long]$e.Groups['val'].Value }
    }
}
$reader.Close()
Close-Current

# Report methods that were requested but not found in the dump.
foreach ($t in $wanted.Keys) {
    if (-not $types.ContainsKey($t)) { $missing.Add("class $t not found"); continue }
    foreach ($m in $wanted[$t]) {
        if (-not ($types[$t].Methods.Name -contains $m)) { $missing.Add("$t.$m not found") }
    }
}

# ---------------- JSON ----------------
$jsonClasses = [ordered]@{}
foreach ($k in ($types.Keys | Sort-Object)) {
    $t = $types[$k]
    $fs = [ordered]@{}
    foreach ($f in $t.Fields) {
        $fs[$f.Name] = [ordered]@{ type = $f.Type; offset = $f.Offset; static = [bool]$f.Static }
    }
    $ms = @()
    foreach ($mm in $t.Methods) {
        $ms += [ordered]@{ name = $mm.Name; signature = $mm.Signature; rva = $mm.Rva; file_offset = $mm.Offset; va = $mm.Va }
    }
    $jsonClasses[$k] = [ordered]@{ namespace = $t.Namespace; typedef_index = $t.Tdi; fields = $fs; methods = $ms }
}

$jsonEnums = [ordered]@{}
foreach ($k in ($enums.Keys | Sort-Object)) {
    $vals = [ordered]@{}
    foreach ($v in $enums[$k].Enum) { $vals[$v.Name] = $v.Value }
    $jsonEnums[$k] = [ordered]@{ namespace = $enums[$k].Namespace; typedef_index = $enums[$k].Tdi; values = $vals }
}

$json = [ordered]@{
    game             = 'Among Us'
    steam_buildid    = '26576233'
    unity            = '2022.3.44f1'
    il2cpp_metadata  = 31
    module           = 'GameAssembly.dll'
    image_base       = '0x180000000'
    dump_tool        = 'Il2CppDumper v6.7.46'
    generated_from   = 'dump/dump.cs'
    classes          = $jsonClasses
    enums            = $jsonEnums
}
$json | ConvertTo-Json -Depth 12 | Set-Content -Path (Join-Path $OutDir 'amongus_offsets.json') -Encoding UTF8

# ---------------- C++ header ----------------
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('// Generated by scripts/gen_offsets.ps1 from dump/dump.cs -- do not edit by hand.')
[void]$sb.AppendLine('// Among Us | Steam build 26576233 | Unity 2022.3.44f1 | IL2CPP metadata v31 | x64')
[void]$sb.AppendLine('//')
[void]$sb.AppendLine('// Field offsets are relative to the managed object start (Il2CppObject header included),')
[void]$sb.AppendLine('// usable directly on a pointer read from GameData.AllPlayers / PlayerControl.LocalPlayer.')
[void]$sb.AppendLine('// STATIC fields live in the class static storage, not in the object: resolve with')
[void]$sb.AppendLine('// il2cpp_class_get_static_field_data (internal) or a runtime pointer scan (external).')
[void]$sb.AppendLine('// Method RVAs are relative to GameAssembly.dll image base (preferred VA 0x180000000).')
[void]$sb.AppendLine('// BUILD: 26576233')
[void]$sb.AppendLine('#pragma once')
[void]$sb.AppendLine('#include <cstdint>')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('namespace amongus {')
[void]$sb.AppendLine('inline constexpr uintptr_t image_base = 0x180000000;')
[void]$sb.AppendLine('inline constexpr int build = 26576233;')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('namespace b26576233 {')

foreach ($k in ($types.Keys | Sort-Object)) {
    $t  = $types[$k]
    $ns = $k -replace '[^A-Za-z0-9_]', '_'
    $full = if ($t.Namespace) { "$($t.Namespace).$k" } else { $k }
    [void]$sb.AppendLine("namespace $ns { // $full, TypeDefIndex $($t.Tdi)")
    foreach ($f in $t.Fields) {
        if ($f.Name -notmatch '^[A-Za-z_][A-Za-z0-9_]*$') { continue }
        $tag = if ($f.Static) { ' // static storage' } else { '' }
        [void]$sb.AppendLine(('inline constexpr uintptr_t {0} = {1};{2}' -f $f.Name, $f.Offset, $tag))
    }
    [void]$sb.AppendLine('}')
}

[void]$sb.AppendLine('')
[void]$sb.AppendLine('namespace method {')
foreach ($k in ($types.Keys | Sort-Object)) {
    $t = $types[$k]
    if ($t.Methods.Count -eq 0) { continue }
    $ns = $k -replace '[^A-Za-z0-9_]', '_'
    [void]$sb.AppendLine("namespace $ns {")
    $seen = @{}
    foreach ($mm in $t.Methods) {
        $id = $mm.Name
        if ($seen.ContainsKey($id)) {
            $seen[$id]++
            $id = '{0}_{1}' -f $mm.Name, $seen[$mm.Name]
        } else { $seen[$id] = 1 }
        [void]$sb.AppendLine(('inline constexpr uintptr_t {0} = {1}; // {2}' -f $id, $mm.Rva, $mm.Signature))
    }
    [void]$sb.AppendLine('}')
}
[void]$sb.AppendLine('} // namespace method')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('namespace enums {')
foreach ($k in ($enums.Keys | Sort-Object)) {
    $ns = $k -replace '[^A-Za-z0-9_]', '_'
    [void]$sb.AppendLine("namespace $ns {")
    foreach ($v in $enums[$k].Enum) {
        [void]$sb.AppendLine(('inline constexpr int {0} = {1};' -f $v.Name, $v.Value))
    }
    [void]$sb.AppendLine('}')
}
[void]$sb.AppendLine('} // namespace enums')
[void]$sb.AppendLine('')
[void]$sb.AppendLine('} // namespace b26576233')
[void]$sb.AppendLine('} // namespace amongus')
Set-Content -Path (Join-Path $OutDir 'amongus_offsets.hpp') -Value $sb.ToString() -Encoding UTF8

"Classes: $($types.Count)  Enums: $($enums.Count)"
foreach ($k in ($types.Keys | Sort-Object)) { "  {0}: {1} fields, {2} methods" -f $k, $types[$k].Fields.Count, $types[$k].Methods.Count }
if ($missing.Count -gt 0) { "Missing:"; $missing | ForEach-Object { "  $_" } }
