# SinglesSlinger Consignment Bridge

![SinglesSlinger + Consignment Bridge](assets/nexus-banner.png)

Stops [Singles Slinger](https://www.nexusmods.com/tcgcardshopsimulator/mods/836) from auto-placing your cards on [Consignment](https://www.nexusmods.com/tcgcardshopsimulator/mods/2182) tables. Consignment tables hold customers' listings, not your singles.

## Requirements

- [BepInEx 5](https://www.nexusmods.com/tcgcardshopsimulator/mods/2) (tested on 5.4.23.2)
- Singles Slinger
- Consignment, which also needs Enhanced Prefab Loader and Enhanced Prefab Loader API

If Singles Slinger isn't installed, the bridge does nothing. If Consignment isn't installed, there's nothing to filter, so the bridge has no effect.

## Install

Copy `SinglesSlingerConsignmentBridge.dll` to:

```
<game folder>\BepInEx\plugins\SinglesSlingerConsignmentBridge\SinglesSlingerConsignmentBridge.dll
```

To check it loaded, look in `BepInEx\LogOutput.log` for:

```
Patched 2/2 SinglesSlinger placement routines (Consignment detected).
```

## The problem

Singles Slinger fills every empty slot on every card shelf in `ShelfManager.m_CardShelfList`. It only skips vintage tables. Consignment builds its tables by cloning the vanilla `CardShelf` and giving the copy the object type `1792627021`. So the tables end up in that list, and Singles Slinger fills them.

## The fix

The bridge adds a Harmony postfix to Singles Slinger's two placement coroutines, `PatchIt.SetCardsOnShelfPerFrame` and `PatchIt.SetGradedCardsOnShelfPerFrame`, and wraps each returned iterator. Singles Slinger reads the shelf list once, on the first `MoveNext`. During that step only, the wrapper swaps in a copy of the list without the excluded tables. It restores the real list in a `finally` block straight away. Customers, saves and the rest of the game never see the filtered list.

This covers every Singles Slinger trigger: F9, F10, day start and customer pickup. It also covers graded and ungraded cards. The bridge doesn't patch the base game.

A table is excluded when its `m_ObjectType` is in **Excluded Object Types**, or when it has Consignment's `ConsignmentStandSettings` component. The component check is a fallback in case a future Consignment version changes the ID.

## Config

The config file is `BepInEx/config/bridge.singlesslinger.consignment.cfg`.

| Setting | Default | |
|---|---|---|
| Enabled | true | |
| Excluded Object Types | `1792627021` | Comma-separated. Add other mods' table IDs here to exclude those tables too. |
| Debug Logging | false | Logs how many tables were hidden from each run. Also lists every card table as Singles Slinger sees it: its type, whether it's excluded or treated as vintage, whether it's boxed, and its empty and not-for-sale slots. |

You can also change these settings in game with Configuration Manager (F1).

**Troubleshooting:** if Singles Slinger reports "0 of N cards placed", check that you placed the **sale** card table. The display card table looks almost the same, but its slots are not for sale, so Singles Slinger skips them.

## Build

```
dotnet build -c Release                  # output in bin\Release
dotnet build -c Release -p:Deploy=true   # also copies the DLL to BepInEx\plugins\SinglesSlingerConsignmentBridge\
```

You need the .NET SDK (any recent version) and a local install of the game with BepInEx. The project compiles against the game's own DLLs and BepInEx's, but doesn't redistribute them. Set the game path in `Directory.Build.props`, or pass `-p:GamePath="X:\...\TCG Card Shop Simulator"`.

| File | Purpose |
|---|---|
| `Plugin.cs` | The whole plugin: config, Harmony patching and the filtered coroutine wrapper |
| `SinglesSlingerConsignmentBridge.csproj` | Project file (assembly name, version) |
| `Directory.Build.props` | Game path, target framework (net48), game and BepInEx references, the `Deploy` target |

## Verified against

- SinglesSlinger 1.9.4 (`com.kritterbizkit.singlesslinger`)
- Consignment 1.0 (`dru.tcgshop.consignment`)
- BepInEx 5.4.23.2, Unity 6000.0.66 (Mono)

If Singles Slinger renames its coroutines, the bridge logs a warning and leaves that routine unfiltered. It doesn't crash.

## License

[MIT](LICENSE). Singles Slinger and Consignment belong to their own authors. This bridge doesn't include or redistribute any of their code.
