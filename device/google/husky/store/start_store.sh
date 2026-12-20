#!/bin/sh
export PATH=/var/jb/usr/bin:/var/jb/bin:/usr/bin:/bin:/usr/sbin:/sbin
ln -sf /husky/lib/libhakios.dylib /tmp/h.dylib
ln -sf /husky/lib/libhakios.sb.dylib /tmp/hs.dylib
ln -sf /husky/lib/libhakios.media.dylib /tmp/hm.dylib
ln -sf /husky/lib/libhakios.app.dylib /tmp/ha.dylib
ln -sf /husky/lib/libhakios.tweaks.dylib /tmp/ht.dylib
ln -sf /var/jb/usr/lib/TweakInject/AnisetteClient.dylib /var/local/sapd/ac.dylib
ln -sf /var/local/sapd/clone_shim.dylib /var/local/sapd/cs.dylib
ln -sf /var/local/sapd/libakd_live.dylib /var/local/sapd/ak.dylib
/var/local/sapd/kexec --file /var/local/sapd/inject.conf
if ! pgrep -x udplog >/dev/null 2>&1; then
    /var/local/sapd/udplog >/dev/null 2>&1 </dev/null &
fi
if ! pgrep -x sapd-ios >/dev/null 2>&1; then
    SAPD_HOME=/var/local/sapd/sapd-home /var/local/sapd/sapd-ios serve >/tmp/sapd.log 2>&1 </dev/null &
fi
killall -9 akd accountsd amsaccountsd itunesstored appstored AppStore Preferences installd com.apple.MobileInstallationHelperService 2>/dev/null || true
