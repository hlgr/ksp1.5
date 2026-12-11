# KSP 1.5 — development candidate

**Not released. Do not install yet.** Ubuntu / Steam Proton / ThinkPad T1g RTX 5070. KSP 1.12.5 with both DLCs, 4K AVP, Parallax Continued, Deferred, OPM, Near/Far Future, Kerbal Colonies + EPL and Planetary Base Systems. No Kerbalism, MKS or paid clouds.

## Quality gates

1. GitHub Actions checks Bash syntax, ShellCheck and JSON, installs the entire candidate in a simulated KSP 1.12.5 game directory, and exports exact installed versions (including transitive dependencies) as a candidate lock artifact. It does not relax KSP version compatibility or bypass CKAN conflicts. It does not test Unity or actual gameplay.
2. Review the CI logs and exact version lock, including all dependencies. Re-test the lock in a clean simulated instance before promoting it to `ksp15.lock.ckan`.
3. Real-game smoke test under Proton: boot to main menu, check KSP.log and ModuleManager errors, load stock craft, launch and land on Mun/Minmus, inspect stock and OPM visuals, build colony and mine/process resources, build/launch a craft via EPL, save and reload. Record RAM/VRAM usage and any problems.
4. Only then publish a stable release on main. Keep the approved lock with the release. Never auto-upgrade a working game.

## Installer

The development script deliberately refuses to run without the reviewed lock. It requires a clean Steam Windows KSP 1.12.5 installation and both DLCs, and copies it into an isolated staging directory under ~/.local/share/ksp15. Existing Steam files and saves are not modified. It verifies the installed set against the lock before publishing a stable symlink at ~/.local/share/ksp15/game. Failed staging directories remain for diagnosis. No automatic updates or overwrites.

The final Proton launcher and real-game smoke test are still outstanding. Do not use this as a released installer.

## Sources

Based on [betterKSP](https://github.com/LckyLke/betterKSP). See [CKAN](https://github.com/KSP-CKAN/CKAN) and [Parallax Continued](https://github.com/Gameslinx/Parallax-Continued). Parallax/Deferred may have version-dependent conflicts; do not bypass the solver. CI uses the current CKAN release; the approved game mod versions will be locked separately.
