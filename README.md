# KSP 1.5

**Experimental prototype — do not run yet.** The compatibility-tested replacement is being prepared on [develop](https://github.com/hlgr/ksp1.5/tree/develop). No stable release has been approved.

KSP 1.12.5 with betterKSP Full, Kerbal Colonies, Extraplanetary Launchpads and Planetary Base Systems. No Kerbalism or MKS. Target: Ubuntu, Steam Proton, ThinkPad T1g RTX 5070.

## Install

Install KSP 1 and both DLCs in Steam, force Proton, launch once and close the game. Steam launch options:

```sh
%command% -force-d3d11 -popupwindow
```

```sh
wget -O ksp_start.sh https://raw.githubusercontent.com/hlgr/ksp1.5/main/ksp_start.sh
bash ksp_start.sh
```

For a custom Steam library, pass the game directory as the first argument. Verify the CKAN instance path at the prompt. The installer modifies the existing Steam installation, backs up saves, Ships and CKAN metadata to ~/.local/share/ksp15/backups, and does not remove existing mods. Use a clean installation for best results. Steam file verification does not remove extra mod files.

## Mods

The manifest is based on [betterKSP](https://github.com/LckyLke/betterKSP), with additional colony modules. CKAN resolves dependencies. Free Astronomer's Visual Pack is used; paid volumetric clouds are not included. Do not layer them over AVP without checking compatibility.

## Status

Initial version; not yet tested on the target machine. Mod identifiers for the colony packages were checked against CKAN metadata, but the complete dependency resolution and in-game compatibility remain untested. Start a new science-mode save after successful installation. This is not a full game backup or a rollback tool.
