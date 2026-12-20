# Examples

Ready-to-use scripts that show what FBToolsUDF can do – some useful, some just for fun. Each script is complete on its own and only needs `_FBExampleCommon.au3` (small helpers) and `..\FBToolsUDF.au3`.

| Script | What it does | Interfaces used |
|---|---|---|
| `FBGuestWLANTimer.au3` | "Party mode": switches the guest WLAN on, shows network name and password in large letters and switches it off again after the set time | TR-064 WLAN |
| `FBCallPopup.au3` | Tray tool: shows incoming calls with the name from the box phonebooks, writes a CSV call log, optionally flashes a smart home lamp on RING | call monitor, TR-064 phonebook, AHA |
| `FBNewDeviceAlert.au3` | "Who is in my network?" – reports devices that are not on the list of known devices (for the task scheduler) | TR-064 hosts |
| `FBBedtime.au3` | "Dinner's ready!" – blocks/allows internet access of a group of devices with one click or by time window | TR-064 host filter |
| `FBFindMyHandset.au3` | The handset is somewhere between the sofa cushions? Lets it ring until it is found | TR-064 click to dial |
| `FBConfigBackup.au3` | Nightly backup of settings and phonebooks of all boxes in the INI, with rotation | firmwarecfg, TR-064 phonebook |
| `FBStatusReport.au3` | HTML status page for one or more boxes: firmware/update, internet, DSL, WLAN, devices, voice messages, missed calls | TR-064, query.lua |
| `FBTAMArchive.au3` | Saves new voice messages as WAV files with date, number and name in the file name, plus an index | TR-064 TAM |
| `FBMorseLamp.au3` | Just for fun: a FRITZ!DECT lamp blinks a text in Morse code | AHA |
| `FBNoBeerBefore4.au3` | Tribute to the famous FRITZ!Box easter egg `#96*6*` ("Kein Bier vor 4" / "Bier holen"): countdown to 16:00 by the box clock, tries the easter egg on a phone, flashes a lamp at 4 and switches the beer fridge on in time | TR-064 time/click to dial, AHA |
| `FBComingHome.au3` | Scenes "home" (radiators to comfort + boost, lamps on, wake the PC) and "leave" (economy temperature, everything off, guest WLAN off) | AHA, TR-064 WOL/WLAN |

## Configuration

The examples look for their configuration in this order:

1. `<ScriptName>.ini` next to the script (e.g. `FBBedtime.ini`)
2. `FBTools.ini` next to the script
3. `FBTools.ini` in the project folder

The box itself is configured in section `[Box]` as described in `FBTools.ini.example`. Settings of the individual examples are in their own sections:

```ini
[GuestWLANTimer]
minutes=120

[CallPopup]
country=49
area=0271
flashain=13077 0012345-1
flashcount=3

[Bedtime]
Tablet Lisa=AA:BB:CC:DD:EE:01
Console=AA:BB:CC:DD:EE:02
blockfrom=21:00
allowfrom=06:30

[Backup]
folder=D:\Backup\FRITZ
keep=14
password=choose-a-strong-password
phonebooks=1

[TAMArchive]
folder=D:\Voice messages

[MorseLamp]
ain=13077 0012345-1
text=SOS
unit=500

[NoBeerBefore4]
phone=DECT: Mobilteil 1
ringat4=0
lampain=13077 0012345-1
fridgeain=
fridgeon=14:30

[ComingHome]
heating=09995 0000645,09995 0000646
boost=20
switches=13077 0012345-1
wol=AA:BB:CC:DD:EE:10
guestwlan=1
```

AINs of smart home devices are shown in the box under *Smart Home > Devices and Groups* or are listed by `_FSBFB_AHA_GetDeviceList()` (see the demo).

Each example writes a log `<ScriptName>.log` next to the script; section `[Log]` of the INI overrides level and file.

## Notes

- Use a dedicated FRITZ!Box user for scripts with only the rights the example needs (listed in the head of each script).
- `FBConfigBackup` and `FBStatusReport` work with several boxes: every INI section with a `host` key is one box.
- Scripts for the task scheduler (`FBNewDeviceAlert /silent`, `FBConfigBackup`, `FBTAMArchive`, `FBBedtime auto`) show no windows in these modes and return meaningful exit codes.
- `FBMorseLamp` and the flash functions of `FBCallPopup` and `FBNoBeerBefore4` switch quickly – use a lamp, not a plug with a relay.
- About the easter egg `#96*6*`: it dates from the early FRITZ!Box years (ISDN phones with a display) and still works today - tested with a FRITZ!Box 7690 and FRITZ!OS 8.25.
- The examples were tested under Wine against the FRITZ!Box simulator in `tests/`, not yet against every real box/firmware.
