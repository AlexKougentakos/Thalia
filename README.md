<p align="center"><img src="brand/icon-rounded.svg" width="96" alt=""></p>
<h1 align="center">Thalia</h1>

<p align="center"><img src="tv-app/docs/screenshots/home.jpg" alt="The home screen on the TV"></p>
<table>
  <tr>
    <td><img src="tv-app/docs/screenshots/details.jpg" alt="A film's page on the TV"></td>
    <td><img src="tv-app/docs/screenshots/player.jpg" alt="The player on the TV"></td>
  </tr>
</table>

<p align="center">
  <b>On the TV:</b> the interface is <a href="https://github.com/dzeliks/noonix-tv">Noonix TV</a> by dzeliks, and these are its own screenshots.<br>
  Ours looks almost the same, with our name, icon and opening animation.
</p>

<table>
  <tr>
    <td><img src="docs/screenshots/phone-home.webp" alt="Browsing on the phone"></td>
    <td><img src="docs/screenshots/phone-title.webp" alt="A film's page on the phone"></td>
    <td><img src="docs/screenshots/phone-remote.webp" alt="The remote on the phone"></td>
    <td><img src="docs/screenshots/phone-versions.webp" alt="Choosing a version on the phone"></td>
  </tr>
</table>

<p align="center">
  <b>On your phone:</b> our own app. Find something, play it on the TV, and use the phone as the remote,<br>
  the keyboard and the subtitle menu. It connects once, with a code shown on the TV.
</p>

## Install it with your AI agent

You need:

- **The device that becomes the TV box:** an old laptop or mini PC with Intel graphics and HDMI.
- **An agent on another computer** that can reach that device over SSH, as an administrator. It can't run on the device itself, because the device restarts into the new system halfway through.

That's all: no USB stick needed. The agent makes room on the internal drive and puts Thalia next to the system that's there now.

**Will the device be wiped?** Not at first. Thalia starts once from its own part of the drive, and switching the device off and on brings the old system back. When everything works, you decide whether the old system can go. Back up anything important before you begin.

Copy this to your agent:

```text
Set up Thalia (https://github.com/AlexKougentakos/Thalia) on a device I'll use as a TV box.
Work from this computer and reach the device over SSH. Never build on the device.

RULES
- Don't shrink, erase or repartition anything, and don't permanently change what the device
  starts from, unless I clearly say yes after you've told me what will change or be lost.
- Before writing to any disk, check its name, size and connection, and show me which one it is.
- The finished image contains my Wi-Fi password. Never upload, publish or commit it, or private/.

1. ASK ME FOR
   The device's SSH address and an administrator login, my Wi-Fi name and password, my time zone,
   my two-letter country code, and whether my files on the device are backed up.

2. CHECK THE DEVICE (only read)
   It needs a 64-bit Intel processor, 64-bit UEFI, at least 2 GB of memory and HDMI. Look at the
   graphics chip, the Wi-Fi chip, the disks, the free space and what it runs now. If it uses
   BitLocker, make sure I have the recovery key first. If something doesn't fit, stop and tell me.

3. PREPARE
   Clone the repo. Read README.md and everything in system/build/ and system/files/.
   Follow "Install it yourself" in the README for private/box.env, the Wi-Fi file and the SSH key.
   The build needs root on Ubuntu or Debian (on Windows: WSL with Ubuntu) and about 25 GB free.

4. FIT IT TO THE DEVICE
   It was made for one laptop (Celeron N2840, 2 GB). Check these against the device:
   - system/build/2-rootfs.sh: Wi-Fi firmware and video driver packages. Newer Intel chips need
     intel-media-va-driver instead of i965-va-driver.
   - system/build/3-image.sh: LIBVA_DRIVER_NAME (i965, or iHD on newer Intel), NOONIX_LOWRAM,
     NOONIX_VIDEO_BITS, the driver list for starting up, and the processor update, which is
     limited to signature 0x30678.
   - system/files/tvbox-gpu expects the i915 driver. tvbox-screen expects the TV on card0,
     HDMI-A-1, at 1080p.

5. BUILD
   Run system/build/0-tools.sh to 3-image.sh in order. You get out/tvbox.img.gz (the system) and
   out/esp/EFI (the files that start it, about 50 MB).
   1-app.sh compiles 12 things at once (-j 12): lower that on a computer with little memory.

6. PUT IT NEXT TO THE OLD SYSTEM
   - Make a new partition of 6 GB or more on the internal drive, of type "Linux filesystem". On
     Windows, shrink C: for it. On Linux, use free space, or shrink a partition if that's possible.
   - Unpack tvbox.img.gz and write everything after its first 1 MB into that partition: the first
     1 MB is only a partition table. Read it back and compare.
   - Back up the EFI partition. Then add out/esp/EFI/tvbox and out/esp/EFI/debian to it and leave
     the rest as it is. If EFI/debian already exists, stop and ask me.
   If there's no way to make room, ask me for a memory card or USB stick (4 GB or more) I can
   erase. Then run 4-card.sh and write out/thalia.img.gz to it: that starts by itself.

7. START IT ONCE
   Add a start entry for \EFI\tvbox\shimx64.efi and use it for the next start only (efibootmgr
   --bootnext on Linux, bcdedit's {fwbootmgr} bootsequence on Windows). Then restart the device.
   The old SSH login stops working here. The box answers as root, with the key from step 3.
   If it doesn't come back within 5 minutes, ask me to switch it off and on: that starts the old
   system again.

8. CHECK
   Put the new address in private/box.env. Then: "systemctl is-active tvbox" on the box says
   active, vainfo lists H264, http://<address>/ answers, and tools/tvshot.sh shows the TV picture.

9. ONLY IF I SAY YES: make it permanent
   Make Thalia the normal start and restart twice to be sure. Removing the old system is a separate
   question: tell me exactly what gets erased, and keep the EFI partition. Our own script for that,
   system/files/install-internal.sh, starts from a card and only accepts one exact laptop. Read it
   as an example, don't run it as it is.

10. FINISH WITH ME
   Tell me the address to open on my phone, and that Android users can install Thalia.apk from the
   repo's latest release instead. I do the setup on the TV with the phone as remote, and
   need my own free TMDB key for it. The sound starts muted: I turn it on in the phone's remote.
   End with what you checked, what you couldn't check and what you changed.
```

## What performance to expect

We tested it on a really old, small laptop: a **Lenovo YOGA 300-11IBY** from around 2015, with a two-core Celeron N2840 and 2 GB of memory. Anything newer should have an easier time.

| On that laptop | |
|---|---|
| **Menus** | Close to a steady 60 frames a second |
| **Films and shows** | H.264 up to 1080p plays smoothly: no dropped frames in our test film |
| **4K, HEVC, AV1, 10-bit** | Too much for this chip, so these are hidden or marked "may stutter" |
| **Starting up** | The TV interface starts about 12 seconds after Linux begins to load |
| **Memory** | About 1.3 GB in use, for the whole system |
| **Doing nothing** | About 1% of the processor |

Much of our work on the TV app went into making it smooth on hardware this weak. This is the same 25-second walk through the menus, measured on the laptop's TV output:

| | Before | Now |
|---|---|---|
| Late frames | 689 | 11 to 17 |
| Time lost to stutter | 13.4 s | 0.11 s |
| Longest freeze | 0.79 s | 0.04 s |

**Other devices:** this laptop is the only one we've tested. The TV system is set up for its Intel graphics, so another computer may need changes in `system/build/3-image.sh`, such as the video driver. A newer chip may also play HEVC and 4K, but we haven't tried.

## Real-Debrid as a library

<img src="docs/screenshots/phone-library.webp" width="300" align="right" alt="Your Real-Debrid films on the phone">

We added [Real-Debrid](https://real-debrid.com) as a library of its own. Connect your account, and the videos already in it show up as your own movies and shows, on the TV and on the phone, with posters, seasons and episodes.

- They sit next to everything else, and play straight from Real-Debrid.
- When you choose a version of a film, the one from your library is in the list too.
- It looks through your 400 newest downloads there.
- The TV box keeps your key and never sends it to the phone.

Nothing is built in: you bring your own Real-Debrid account, and any Stremio add-ons you want. Only watch what you have the right to.

<br clear="right">

## Install it yourself

The TV system has no ready-made download, because it's built for your home, with your Wi-Fi and your key inside. Expect to use a terminal. The Android app is ready to install from [Releases](https://github.com/AlexKougentakos/Thalia/releases/latest).

**You need**

- A PC with a 64-bit Intel processor, Intel graphics, UEFI, HDMI and at least 2 GB of memory. This becomes the TV box.
- Another computer with Ubuntu or Debian, or Windows with [WSL](https://learn.microsoft.com/windows/wsl/install) (Ubuntu) and [Git](https://git-scm.com), and about 25 GB free.
- A memory card or USB stick of 4 GB or more. **It gets erased.**
- A free [TMDB](https://www.themoviedb.org/settings/api) API key. It fills the home screen with films and shows.

**1. Get the code and fill in your details.** In Git Bash or a Linux terminal, with your own Wi-Fi, time zone and country:

```bash
git clone https://github.com/AlexKougentakos/Thalia && cd Thalia
mkdir -p private out
[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519
cp ~/.ssh/id_ed25519.pub private/tv.pub

cat > private/box.env <<'END'
BOX=
ZONE=Europe/Paris
COUNTRY=FR
END

cat > private/home.nmconnection <<'END'
[connection]
id=home
type=wifi

[wifi]
ssid=YOUR WI-FI NAME

[wifi-security]
key-mgmt=wpa-psk
psk=YOUR WI-FI PASSWORD
END
```

**2. Build it.** On Windows, open Ubuntu in the Thalia folder with `wsl -d Ubuntu -u root`. On Linux, use `sudo -i` and go to the folder. Then:

```bash
apt-get update && apt-get install -y rsync fdisk
bash system/build/0-tools.sh     # the tools for the rest
bash system/build/1-app.sh       # the TV app: about 20 minutes on our PC
bash system/build/2-rootfs.sh    # a small Debian system
bash system/build/3-image.sh private/home.nmconnection private/tv.pub out
bash system/build/4-card.sh out  # makes out/thalia.img.gz
```

**3. Write the card.** Open `out/thalia.img.gz` in [balenaEtcher](https://etcher.balena.io), pick your card or stick, and write it. Don't share this file: your Wi-Fi password is in it.

**4. Start from it.** Put it in the PC, connect the TV, and choose it in the boot menu (often F12, F11 or Esc right after switching on). The PC's own system stays as it was: take the card out and it starts like before.

**5. Connect your phone.** Scan the code on the TV, or type the address below it, and enter the code the TV shows. It works in the browser of any phone. On Android you can install the app instead (`Thalia.apk` from [Releases](https://github.com/AlexKougentakos/Thalia/releases/latest)): it finds the box by itself on your home Wi-Fi. Follow the setup on the TV with the phone as the remote, and add your TMDB key there. The sound starts muted, so turn it on in the remote.

**6. For later.** Put the address from the TV after `BOX=` in `private/box.env`, so the commands under [Everyday work](#everyday-work) can find the box. They also build the Android app, if you have Windows and Android Studio. On a box that runs only from the card, **Update TV** ends by saying the backup card isn't updated. That's normal: there is no backup then.

You can leave it on the card for good. To have it on the internal drive, without a card, let [an agent](#install-it-with-your-ai-agent) do it over SSH.

**How far we've tested this:** our own laptop was set up by an agent over SSH, with a memory card as the first step. Starting from a card and starting next to an old system both work in a virtual PC with Secure Boot on. We haven't tried either on a second real one. If yours has trouble with Wi-Fi or the picture, the parts to change are listed in step 4 of the [agent instructions](#install-it-with-your-ai-agent).

## What is where

| Folder | What |
|---|---|
| `tv-app/` | The TV app. First commit = the original, unchanged. Everything after it is ours. |
| `tv-app/core/src/phone_app/` | The phone page. |
| `tv-app/core/src/remote.rs` | What the phone may do on the TV, and pairing. |
| `phone-app/android/` | The Android app around the page. |
| `phone-app/art/` | Service logos and language flags. `python phone-app/art/build.py phone-app/art tv-app/core/src/phone_app/app.js` puts them into the page. |
| `docs/screenshots/` | The phone pictures above. |
| `phone-app/test/` | A pretend TV (`mock.mjs`) and a browser check (`look.mjs`). |
| `system/build/` | Builds the TV app and the whole system, in order `0` to `4`. |
| `system/files/` | Helpers and settings that go on the box. |
| `system/vm/` | Tries the finished system in a virtual machine. |
| `tools/` | Working on a running box. |
| `brand/` | Icon drawings. |
| `private/` | **Never in git.** Signing key and its password, the finished Android app, and `box.env`: `BOX` (address of the box), `BOX_KEY` (SSH key file), and for building the system `ZONE` (like `Europe/Paris`) and `COUNTRY` (like `FR`). |

## Everyday work

Run from Git Bash on Windows, with WSL (Ubuntu) installed.

| To | Run |
|---|---|
| Put the latest app on the phone and open it | `tools\run-phone.cmd` (T3 Code: **Run on Mobile**) |
| Put the latest version on the TV | `tools\run-tv.cmd` (T3 Code: **Update TV**), about 5 minutes |
| Update the phone page (no restart) | `bash tools/page.sh` |
| Build the TV app only | `bash tools/deploy.sh build` |
| Build it and put it on the box | `bash tools/deploy.sh`, then `bash tools/tv.sh 'systemctl restart tvbox'` |
| Run the tests | `wsl -d Ubuntu -u root -- bash tools/test-core.sh` (not while building) |
| Build the Android app | `bash phone-app/android/build.sh` (add `public` for one to share, without your box's address) |
| Copy everything to the backup card | `bash tools/tv.sh tvbox-synccard` |
| Screenshot of the TV | `bash tools/tvshot.sh tv.png` |

## The box

The main system is on the laptop's internal drive, with a backup on the memory card that starts by itself if the main one fails.

Keep `private/tvbox.keystore` and `private/keystore.pass` safe: without them the Android app can't be updated, only
removed and installed again. On the box, services and settings still use the old working name `tvbox`.

## Licence

Named after the Greek Muse of comedy, whose sign is the laughing theatre mask.

GPL-3.0, like Noonix TV. See [LICENSE](LICENSE) and [CREDITS.md](CREDITS.md).
