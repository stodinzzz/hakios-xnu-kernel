# store/ — App Store sur husky (port de scion-crownlte/store, 2026-12-20)

Fichiers portes tels quels avec /redwood -> /husky : anisette.m (AnisetteClient.dylib),
prefs_anisette.m (stubs SSDevice -42184 / AMSFairPlayContext 505 + hooks AMSAnisette),
clone_shim.m (installd stagingMode 2->1), server.py (pont Anisette macOS :6969),
start_store.sh, kexec.c, udplog.c, com.husky.store.plist.

inject.conf (template) : injection dans accountsd/amsaccountsd/itunesstored/appstored/AppStore/Preferences,
installd/MobileInstallationHelperService, akd.

Pont : Mac reel (oracle Anisette/SP + sapd-ios FairPlay SAP sur 127.0.0.1:8099) atteint via USB Ethernet du tel.
Murs: apps FairPlay cryptid=1 (SEP Apple absent sur Tensor) et iCloud (Absinthe).
