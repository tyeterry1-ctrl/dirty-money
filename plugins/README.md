# Plugins

The seven `.asi` plugins in the release zip are built from these files. Each one, rebuilt with the commands below,
is byte-for-byte the shipped file apart from the build stamps stored inside it.

| Plugin | Source | What it does |
| --- | --- | --- |
| HardmodeUpdates.asi | `hardmodeupdates.c` | Optional daily GitHub release check for Sunset Holdings. |
| HardmodeBag.asi | `hardmodebag.c` | Takes loot out of the carried bag, or resets money, only when Dirty Money asks. Idle otherwise. |
| HardmodeSave.asi | `hardmodesave.c` | Tells Dirty Money which save the game loaded and wrote. Reads and changes nothing. |
| HardmodeScreen.asi | `hardmodescreen.c` | Stops the game's own screen flashing through the Sunset Holdings phone screen, and stays out of the way of Steam's overlay. |
| HardmodeWallet.asi | `wallet.cpp` | Sets the wallet amount when Dirty Money asks (offline only, at most $20,000), using ViceHook's money functions. |
| HeistOutfit.asi | `heistoutfit2.c` | Puts the heist outfits on and your own clothes back afterwards. |
| ModmeeFix.asi | `modmeefix.c` | Lets Modmee find the running game when ViceHook is loaded. |

## Building

The six C plugins use [Zig](https://ziglang.org) 0.13.0 as the compiler:

```
zig cc -target x86_64-windows-gnu -O2 -shared -s hardmodeupdates.c -lwinhttp -lshell32 -lole32 -o HardmodeUpdates.asi
zig cc -target x86_64-windows-gnu -O2 -Wno-everything -shared -s hardmodesave.c -o HardmodeSave.asi
zig cc -target x86_64-windows-gnu -O2 -Wno-everything -shared -s hardmodescreen.c -o HardmodeScreen.asi
zig cc -target x86_64-windows-gnu -O2 -Wno-everything -shared -s modmeefix.c -o ModmeeFix.asi
zig cc -target x86_64-windows-gnu -O2 -Wno-everything -shared -s hardmodebag.c -o HardmodeBag.asi
zig cc -target x86_64-windows-gnu -O2 -Wno-everything -shared heistoutfit2.c -o HeistOutfit2.asi
```

HeistOutfit was built as `HeistOutfit2.asi`, without `-s`, and renamed. The name is stored inside the file, so build it under that
name to get an identical file.

HardmodeWallet uses Visual Studio 2022 (x64 Native Tools prompt) and the ViceHook 0.14.2 SDK
([github.com/0x000NULL/vicehook](https://github.com/0x000NULL/vicehook), MIT licence) for `main.h` and `ViceHook.lib`:

```
cl /nologo /std:c++17 /W4 /EHsc /MT /O2 /LD /I"<SDK>\inc" wallet.cpp "<SDK>\lib\ViceHook.lib" /link /OUT:HardmodeWallet.asi
```

## SHA-256 of the files in the 0.44.0 zip

```
29569b6fc8e638d0de859f5214c94aa3fe4637b4958e5644d3be94a00a0baffc  HardmodeUpdates.asi
b074a8efe08f47691e9e176f4d30dd7d6e3ec82a082d4a8366217d6175624cc8  HardmodeBag.asi
8bc183539979bdf68ef2139888b481c956f32aac599cafc70d7e2de181a7f115  HardmodeSave.asi
9e3d4fe12ea2c5ac8c89c0e4b2bf50665452029ca10c86aa8d9496bd36073f37  HardmodeScreen.asi
8b4ee09b3a94f7f6ad137082da17d4cf872742b16af2d85276e8e4f27a17e985  HardmodeWallet.asi
43563107c25c984b4c8eb65aaa85003ab57b911ea331035791e7074c4d396516  HeistOutfit.asi
26383187f1c5fa2ced4b6095d3bbd771ed103186b0d26e74aa694f4bf793eed3  ModmeeFix.asi
```
