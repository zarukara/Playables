# Local compatibility patch for Playworks 7.2.0 on Unity 6000.3.8f1.
# Run from PowerShell; the official vendor archive is not modified.
# Historical tool: Unity 6000.0.50f1 uses the OFFICIAL DLL, restored with -Restore.
# This script is never run automatically and refuses to apply on Unity 6.0.
[CmdletBinding()]
param(
    [string]$UnityEditor = 'C:\Program Files\Unity\Hub\Editor\6000.3.8f1\Editor',
    [switch]$Restore
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent
$dllPath = Join-Path $projectRoot 'Tools/Playworks/7.2.0/scripts/Editor/EditorScripts.dll'
$backupPath = Join-Path $projectRoot '.utmp/playworks-unity63/EditorScripts.original.dll'
$originalHash = 'A8D1A6F5C87DBE81B53BCC310CC13FBF4CB31B62C2E7C7B05A34136F8B38421F'
$patchedHash = '1E9938C1B45E7AC549B747D67961D386A0580AE2522C4866AEF7B3315DC93270'
function HashOf([string]$path) { (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash }
if ($Restore) {
    if ((HashOf $backupPath) -ne $originalHash) { throw 'Original DLL backup has an unexpected hash.' }
    if ((HashOf $dllPath) -notin @($originalHash, $patchedHash)) { throw 'Installed DLL has other changes; refusing to overwrite it.' }
    Copy-Item -LiteralPath $backupPath -Destination $dllPath -Force
    Write-Output 'Restored official Playworks DLL. Refresh Unity to reload it.'
    return
}
if ((Get-Content -LiteralPath (Join-Path $projectRoot 'ProjectSettings/ProjectVersion.txt') -Raw) -notmatch 'm_EditorVersion: 6000\.3\.8f1\r?\n') {
    throw 'This patch is verified only for Unity 6000.3.8f1.'
}
$package = Get-Content -LiteralPath (Join-Path $projectRoot 'Tools/Playworks/7.2.0/scripts/package.json') -Raw | ConvertFrom-Json
if ($package.version -ne '7.2.0') { throw 'Expected Playworks 7.2.0.' }
if ((HashOf $dllPath) -eq $patchedHash) { Write-Output 'Verified patch is already installed. No changes made.'; return }
if ((HashOf $dllPath) -ne $originalHash) { throw 'DLL differs from the verified official 7.2.0 DLL. No changes made.' }

Add-Type -Path (Join-Path $UnityEditor 'Data/Managed/Unity.Cecil.dll')
$parameters = New-Object Mono.Cecil.ReaderParameters
$parameters.InMemory = $true
$plugin = [Mono.Cecil.AssemblyDefinition]::ReadAssembly($dllPath, $parameters)
$editor = [Mono.Cecil.AssemblyDefinition]::ReadAssembly((Join-Path $UnityEditor 'Data/Managed/UnityEngine/UnityEditor.CoreModule.dll'), $parameters)
$engine = [Mono.Cecil.AssemblyDefinition]::ReadAssembly((Join-Path $UnityEditor 'Data/Managed/UnityEngine/UnityEngine.CoreModule.dll'), $parameters)
$tempPath = "$dllPath.patched"
try {
    $builtin = $editor.MainModule.GetType('UnityEditor.BuiltinResource')
    $field = @($builtin.Fields | Where-Object Name -eq 'm_EntityId')
    if ($field.Count -ne 1 -or $field[0].FieldType.FullName -ne 'UnityEngine.EntityId') { throw 'Unexpected BuiltinResource API.' }
    if (@($builtin.Fields | Where-Object Name -eq 'm_InstanceID').Count) { throw 'Legacy field is present; this patch is unnecessary.' }
    $entity = $engine.MainModule.GetType('UnityEngine.EntityId')
    $conversion = @($entity.Methods | Where-Object {
        $_.Name -eq 'op_Implicit' -and $_.IsPublic -and $_.IsStatic -and
        $_.ReturnType.FullName -eq 'System.Int32' -and $_.Parameters.Count -eq 1 -and
        $_.Parameters[0].ParameterType.FullName -eq 'UnityEngine.EntityId'
    })
    if ($conversion.Count -ne 1) { throw 'Expected the public EntityId-to-int conversion.' }
    # Tokens identify the exact obfuscated method; culture-aware name comparison is unsafe here.
    $method = $plugin.MainModule.LookupToken([int]0x06001885)
    if ($method.DeclaringType.MetadataToken.ToInt32() -ne 0x020004eb -or -not $method.HasGenericParameters) { throw 'Unexpected resource collector.' }
    $nameCall = @($method.Body.Instructions | Where-Object Offset -eq 0x99)[0]
    $unbox = @($method.Body.Instructions | Where-Object Offset -eq 0xa3)[0]
    if ($nameCall.OpCode.Code.ToString() -ne 'Call' -or $nameCall.Operand.ReturnType.FullName -ne 'System.String' -or
        $unbox.OpCode.Code.ToString() -ne 'Unbox_Any' -or $unbox.Operand.FullName -ne 'System.Int32') { throw 'Unexpected original IL.' }

    # BuiltinResource.m_InstanceID (int) became m_EntityId (EntityId) in Unity 6.3.
    # Preserve the collector's existing int IDs using Unity's public conversion.
    $nameCall.OpCode = [Mono.Cecil.Cil.OpCodes]::Ldstr
    $nameCall.Operand = 'm_EntityId'
    $unbox.Operand = $plugin.MainModule.ImportReference($entity)
    $convertCall = [Mono.Cecil.Cil.Instruction]::Create([Mono.Cecil.Cil.OpCodes]::Call, $plugin.MainModule.ImportReference($conversion[0]))
    $method.Body.GetILProcessor().InsertAfter($unbox, $convertCall)

    $backupDirectory = Split-Path $backupPath -Parent
    [IO.Directory]::CreateDirectory($backupDirectory) | Out-Null
    if (Test-Path -LiteralPath $backupPath) {
        if ((HashOf $backupPath) -ne $originalHash) { throw 'Refusing to overwrite an unexpected backup.' }
    } else { Copy-Item -LiteralPath $dllPath -Destination $backupPath }
    $plugin.Write($tempPath)
} finally {
    $plugin.Dispose(); $editor.Dispose(); $engine.Dispose()
}
# Reopen the emitted file before replacing the installed DLL.
$verified = [Mono.Cecil.AssemblyDefinition]::ReadAssembly($tempPath, $parameters)
try {
    $instructions = $verified.MainModule.LookupToken([int]0x06001885).Body.Instructions
    $patchedField = @($instructions | Where-Object { $_.OpCode.Code.ToString() -eq 'Ldstr' -and $_.Operand -ceq 'm_EntityId' })
    $patchedConversion = @($instructions | Where-Object { $_.OpCode.Code.ToString() -eq 'Call' -and $_.Operand.FullName -eq 'System.Int32 UnityEngine.EntityId::op_Implicit(UnityEngine.EntityId)' })
    if ($patchedField.Count -ne 1 -or $patchedConversion.Count -ne 1) { throw 'Patched IL verification failed.' }
} finally { $verified.Dispose() }
if ((HashOf $tempPath) -ne $patchedHash) { throw 'Patched DLL differs from the verified output. Installed DLL was not changed.' }
Copy-Item -LiteralPath $tempPath -Destination $dllPath -Force
Remove-Item -LiteralPath $tempPath
Write-Output "Patched DLL SHA256: $(HashOf $dllPath)"
Write-Output 'Refresh Unity to reload the plugin. Roll back with this script -Restore.'
