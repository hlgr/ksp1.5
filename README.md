# KSP 1.5 — development candidate

**Not released. Do not install yet.** Ubuntu 26.04 / GOG Windows offline installers / UMU + GE-Proton / ThinkPad T1g RTX 5070. KSP 1.12.5 with both DLCs, 4K AVP, Parallax Continued, Deferred, OPM, Near/Far Future, Kerbal Colonies + EPL and Planetary Base Systems. No Kerbalism, MKS or paid clouds.

## Quality gates

1. GitHub Actions checks Bash syntax, ShellCheck and JSON, installs the entire candidate in a simulated KSP 1.12.5 game directory, and exports exact installed versions (including transitive dependencies) as a candidate lock artifact. It does not relax KSP version compatibility or bypass CKAN conflicts. It does not test Unity or actual gameplay.
2. Review the CI logs and exact version lock, including all dependencies. Re-test the lock in a clean simulated instance before promoting it to `ksp15.lock.ckan`.
3. Real-game smoke test under standalone UMU + GE-Proton: boot to main menu, check KSP.log and ModuleManager errors, load stock craft, launch and land on Mun/Minmus, inspect stock and OPM visuals, build colony and mine/process resources, build/launch a craft via EPL, save and reload. Record RAM/VRAM usage and any problems.
4. Only then publish a stable release on main. Keep the approved lock with the release. Never auto-upgrade a working game.

## GOG installation (development candidate, not released)

Purchase KSP 1 and both DLCs (Making History and Breaking Ground) on GOG. In your GOG library download **Windows offline backup installers** for version 1.12.5.03190, ideally English, including every accompanying .bin file. Do not download the Linux version or Galaxy installer. Put all files in `~/Downloads` (or supply a different directory as the first argument).

Once a stable release is published, clone it under `~/git` and run the installer as your regular user:

```bash
mkdir -p ~/git
git clone https://github.com/hlgr/ksp1.5.git ~/git/ksp1.5
cd ~/git/ksp1.5
bash ksp_start.sh
```

The installer intentionally refuses to run without the reviewed mod lock. It extracts the base game and DLCs with innoextract into an isolated staging directory under ~/.local/share/ksp15, checks the game version and DLC directories, installs only reviewed mod versions via CKAN, and checks the resulting versions before publication. Source installers are not modified. No Steam account, Steam client, GOG Galaxy, Lutris or Heroic is required.

On Ubuntu 26.04, the installer calls `ksp_ubuntu_first.sh` to install Mono and libgdiplus. You can also run it separately with `bash ksp_ubuntu_first.sh`. It verifies the SHA-256 of the official standalone CKAN 1.36.4 download and installs the wrapper at `~/.local/bin/ckan`. It links Mono’s `~/.config/.mono/new-certs/Trust` to `/etc/ssl/certs` when no trust store exists and preserves any existing store.

It installs official UMU 1.4.4 Ubuntu 26.04 amd64 packages, downloads candidate GE-Proton11-17 x86_64 from the upstream release with SHA-512 verification, uses a dedicated Wine prefix, and creates a GNOME launcher. UMU downloads its own required container runtime. Vulkan and NVIDIA drivers must be functional. The Proton version is pinned for reproducibility but is not yet validated in-game.

The first-run runtime download needs internet. No automatic game/mod/Proton updates or overwrite of an existing installation. No proprietary game files are stored in GitHub or CI. The GOG extraction layout, UMU installation and actual game launch still require testing with the user's legitimately purchased offline installers. A failed CKAN test is a release blocker.

```text
~/.local/share/ksp15/
  game -> staging.XXXXXX/
  prefix/
  proton/GE-Proton11-17/
  logs/launch.log
  launch.sh
```

## Power profile and graphics

The launcher requests the Performance profile during play where available. It uses a profile hold on systems with `powerprofilesctl launch`. On older systems it saves and restores the previous profile around gameplay.

During a fresh install, `ksp_start.sh` applies the tested graphics settings before publishing the installation. If the GOG files lack `settings.cfg`, the installer starts the staged game once to let KSP generate it. Wait for the main menu and quit KSP so installation can finish.

To reapply the settings separately, close KSP and run this from `~/git/ksp1.5`:

```bash
python3 ksp_graphics.py
```

You can pass a different `settings.cfg` path explicitly. The command applies 1920 × 1200 fullscreen, 150% UI scale, maximum texture quality (`TEXTURE_QUALITY = 0`), Terrain High, the observed FSAA-off value (`ANTI_ALIASING = 1`), and a 120 FPS limit. Parallax settings stay as installed. Rerunning the installer leaves an existing installation alone. Normal game launches keep your current settings.

## Sources

Based on [betterKSP](https://github.com/LckyLke/betterKSP). See [CKAN](https://github.com/KSP-CKAN/CKAN) and [Parallax Continued](https://github.com/Gameslinx/Parallax-Continued). Parallax/Deferred may have version-dependent conflicts; do not bypass the solver. CI uses CKAN 1.36.4 and replays the checked-in version lock in a clean simulated instance.
