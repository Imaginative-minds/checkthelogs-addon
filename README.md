# CheckTheLogs WoW Addon

In-game World of Warcraft companion addon for [CheckTheLogs](https://checkthelogs.app).

- Shows only inside dungeons & raids (hidden in open world, BGs, and arenas; `/ctl` opens manually anywhere)
- Animates in on instance entry with the current instance name synced automatically
- Captures raid bag consumables & weapon temporary enchants on encounter pull/end via `PARTY`/`RAID` addon comms
- Auto-installed and kept up to date by the CheckTheLogs Desktop Companion

## Manual Install

Download the latest `CheckTheLogs-*.zip` from [Releases](https://github.com/Imaginative-minds/checkthelogs-addon/releases) and extract the `CheckTheLogs` folder into `<WoW>/_forever_/Interface/AddOns/`.

## Test Locally

```sh
luajit -bl CheckTheLogs/CheckTheLogs.lua >/dev/null
luajit tests/CheckTheLogs_test.lua
```
