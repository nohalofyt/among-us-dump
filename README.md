# Among Us — IL2CPP Dump (build 26576233)

Dump estático da build atual do jogo instalada via Steam. Serve de base para resolução de
ponteiros/offsets em ferramentas externas ou internas.

## Build

| Item | Valor |
|---|---|
| Jogo | Among Us (Steam, AppID 945360) |
| Steam buildid | `26576233` |
| Unity | `2022.3.44f1` (`c3ae09b9f03c`) |
| Arquitetura | x64 (`PE machine 0x8664`) |
| IL2CPP metadata | v31 |
| IL2CPP runtime | v31 |
| `GameAssembly.dll` | 55.213.056 bytes |
| `global-metadata.dat` | 15.566.456 bytes |
| CodeRegistration | `0x18269EFF0` |
| MetadataRegistration | `0x182AEF7C0` |

Ferramenta: **Il2CppDumper v6.7.46** (`Il2CppDumper-win-v6.7.46.zip`), executada contra
`GameAssembly.dll` + `Among Us_Data/il2cpp_data/Metadata/global-metadata.dat`.

## Conteúdo

```
dump/
  dump.cs            31.151.474 bytes — classes, campos (com offset), métodos (com RVA)
  script.json        87.269.447 bytes — 203.046 métodos, 120.278 endereços (IDA/Ghidra)
  il2cpp.h           45.112.354 bytes — structs C para análise estática
  stringliteral.json  1.548.324 bytes — 17.687 strings literais
  DummyDll/                    79 DLLs — assemblies reconstruídos (dnSpy/ILSpy)
```

## Classes-chave

| Classe | TypeDefIndex |
|---|---|
| `GameData` | 686 |
| `NetworkedPlayerInfo` | 692 |
| `HudManager` | 919 |
| `MeetingHud` | 980 |
| `AmongUsClient` | 1174 |
| `PlayerControl` | 1478 |
| `RoleBehaviour` | 1671 |
| `RoleManager` | 1677 |
| `ShipStatus` | 1841 |
| `InnerNetClient` | 2342 |
| `InnerNetObject` | 2345 |
| `RoleTypes` (enum) | 2462 |

### `NetworkedPlayerInfo` (TypeDefIndex 692) — campos

| Campo | Offset |
|---|---|
| `PlayerId` | `0x38` |
| `ClientId` | `0x3C` |
| `FriendCode` | `0x40` |
| `Puid` | `0x48` |
| `RoleType` | `0x50` |
| `RoleWhenAlive` | `0x52` |
| `Outfits` | `0x58` |
| `PlayerLevel` | `0x60` |
| `Disconnected` | `0x64` |
| `Role` | `0x68` |
| `Tasks` | `0x70` |
| `IsDead` | `0x78` |
| `WasEjected` | `0x79` |
| `_object` | `0x80` |

### `RoleTypes` (TypeDefIndex 2462) — valores

`Crewmate=0`, `Impostor=1`, `Scientist=2`, `Engineer=3`, `GuardianAngel=4`,
`Shapeshifter=5`, `CrewmateGhost=6`, `ImpostorGhost=7`, `Noisemaker=8`, `Phantom=9`,
`Tracker=10`, `Detective=12`, `Viper=18`, `Judge=19`, `SpiritGuide=21`.

## Notas

- Offsets e RVAs valem **só** para a build `26576233`. Qualquer atualização do jogo invalida
  os valores; re-dumpar e comparar.
- `dump.cs` traz `// RVA:` e `// Offset:` para cada método, e `// 0xNN` para cada campo.
- `script.json` é o artefato para importar símbolos no IDA/Ghidra.
- `DummyDll/` serve para navegar a hierarquia em dnSpy/ILSpy; não são assemblies executáveis.

## Offsets curados

`offsets/` tem a extração enxuta para uso direto: `amongus_offsets.hpp`, `amongus_offsets.json`
e o gerador `scripts/gen_offsets.ps1`. Ver `offsets/README.md` para semântica de campo
estático, RVA e image base.
