# Among Us — Offsets curados (build 26576233)

Extração enxuta do `dump/dump.cs` deste repositório: só as classes que importam para
leitura de estado e chamadas de rede, com offset de campo e RVA de método prontos.

| Item | Valor |
|---|---|
| Jogo | Among Us (Steam, AppID 945360) |
| Steam buildid | `26576233` |
| Unity | `2022.3.44f1` |
| IL2CPP metadata | v31 |
| Módulo | `GameAssembly.dll` (x64) |
| Image base | `0x180000000` |
| Fonte | `dump/dump.cs` (Il2CppDumper v6.7.46) |

## Arquivos

| Arquivo | Conteúdo |
|---|---|
| `amongus_offsets.hpp` | Header C++20 com campos, RVAs de método e enums em `amongus::b26576233` |
| `amongus_offsets.json` | Mesmo conteúdo em JSON (campos, métodos com assinatura, enums) |
| `../scripts/gen_offsets.ps1` | Gerador; re-executa depois de atualizar `dump/dump.cs` |

## Semântica

- **Offset de campo**: relativo ao início do objeto gerenciado, já incluindo o header de
  16 bytes do `Il2CppObject`. Um ponteiro lido de `GameData.AllPlayers` aceita
  `ptr + 0x50` direto para `NetworkedPlayerInfo.RoleType`.
- **Campo `static`**: não existe no objeto. O offset é dentro do bloco de estáticos da
  classe; resolva com `il2cpp_class_get_static_field_data` (internal) ou procura de
  ponteiro em runtime (external). `GameData.Instance`, `PlayerControl.LocalPlayer` e
  `AmongUsClient.Instance` são desse tipo.
- **RVA de método**: relativo à base de `GameAssembly.dll`. VA = `0x180000000 + RVA`
  (o módulo carrega na base preferida nesta build).
- Overloads aparecem com sufixo (`SnapTo_2`, `RpcUpdateSystem` duplicado no JSON com
  assinatura distinta).

## Classes incluídas

| Classe | TypeDefIndex | Campos | Métodos |
|---|---|---|---|
| `GameData` | 686 | 12 | — |
| `NetworkedPlayerInfo` | 692 | 14 | — |
| `NetworkedPlayerInfo.PlayerOutfit` | 688 | 12 | — |
| `NetworkedPlayerInfo.TaskInfo` | 687 | 3 | — |
| `PlayerControl` | 1478 | 59 | 9 |
| `RoleBehaviour` | 1671 | 29 | — |
| `RoleManager` | 1677 | 8 | — |
| `MeetingHud` | 980 | 41 | 4 |
| `PlayerVoteArea` | 987 | 30 | — |
| `ShipStatus` | 1841 | 56 | 3 |
| `InnerNetClient` | 2342 | 43 | — |
| `AmongUsClient` | 1174 | 16 | — |
| `HudManager` | 919 | 54 | — |
| `PlayerPhysics` | 1494 | 12 | — |
| `CustomNetworkTransform` | 1052 | 15 | 3 |
| `Vent` | 1854 | 17 | — |
| `DeadBody` | 1418 | 5 | — |

Enums: `RoleTypes`, `RoleTeamTypes`, `SystemTypes`, `InnerNetClient.GameStates`.

## Exemplo de leitura (external, ilustrativo)

```cpp
// base e handle já validados; pointer já resolvido via GameData.AllPlayers
std::uint8_t roleType = 0;
ReadProcessMemory(h, reinterpret_cast<LPCVOID>(playerInfo + amongus::b26576233::NetworkedPlayerInfo::RoleType),
                  &roleType, sizeof(roleType), nullptr);   // RoleTypes: 1 = Impostor
```

## Regenerar

```
powershell -ExecutionPolicy Bypass -File scripts/gen_offsets.ps1
```

O script lê `dump/dump.cs` e reescreve os dois arquivos. Qualquer patch do jogo invalida
os valores: re-dumpar, re-gerar, comparar antes de usar.
