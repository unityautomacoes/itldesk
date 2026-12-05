#!/bin/bash
# Gera o pacote .deb do UnityDesk (Ubuntu/Debian) a partir do bundle do Flutter.
# Reaproveita os arquivos do pacote do RustDesk em res/, trocando o nome para unitydesk:
# o app usa o próprio nome em minúsculas para o serviço, o processo e os atalhos.
# Uso: package-deb.sh <versão> <pasta do bundle> <arquivo .deb de saída>
set -euo pipefail

VERSION="$1"
BUNDLE="$2"
OUT="$3"
RES="$(cd "$(dirname "$0")/.." && pwd)"
PKG="$(mktemp -d)"
trap 'rm -rf "$PKG"' EXIT

brand() { sed -e 's/rustdesk/unitydesk/g' -e 's/RustDesk/UnityDesk/g' "$1"; }

APP="$PKG/usr/share/unitydesk"
install -d "$PKG/usr/bin" "$APP/files/systemd" "$PKG/usr/share/applications" "$PKG/DEBIAN" \
  "$PKG/usr/share/icons/hicolor/256x256/apps" "$PKG/usr/share/icons/hicolor/128x128/apps"

cp -a "$BUNDLE"/. "$APP/"
mv "$APP/rustdesk" "$APP/unitydesk"
brand "$RES/rustdesk.service" > "$APP/files/systemd/unitydesk.service"
printf '#!/bin/sh\n' > "$APP/files/polkit"
chmod 755 "$APP/files/polkit"
brand "$RES/rustdesk.desktop" > "$PKG/usr/share/applications/unitydesk.desktop"
brand "$RES/rustdesk-link.desktop" > "$PKG/usr/share/applications/unitydesk-link.desktop"
cp "$RES/128x128@2x.png" "$PKG/usr/share/icons/hicolor/256x256/apps/unitydesk.png"
cp "$RES/128x128.png" "$PKG/usr/share/icons/hicolor/128x128/apps/unitydesk.png"

for f in preinst postinst prerm postrm; do
  brand "$RES/DEBIAN/$f" > "$PKG/DEBIAN/$f"
  chmod 755 "$PKG/DEBIAN/$f"
done

cat > "$PKG/DEBIAN/control" <<CONTROL
Package: unitydesk
Section: net
Priority: optional
Version: $VERSION
Architecture: amd64
Maintainer: Unity Automacoes
Homepage: https://itldesk.unityautomacoes.com.br
Installed-Size: $(du -sk --exclude=DEBIAN "$PKG" | cut -f1)
Depends: libgtk-3-0t64 | libgtk-3-0, libxcb-randr0, libxdo3 | libxdo4, libxfixes3, libxcb-shape0, libxcb-xfixes0, libasound2t64 | libasound2, libsystemd0, curl, libva2, libva-drm2, libva-x11-2, libgstreamer-plugins-base1.0-0, gstreamer1.0-pipewire
Recommends: libayatana-appindicator3-1
Description: UnityDesk - acesso remoto da Unity Automacoes
CONTROL

(cd "$PKG" && find usr -type f -exec md5sum {} + > DEBIAN/md5sums)
dpkg-deb --root-owner-group -Zxz -b "$PKG" "$OUT"
dpkg-deb --info "$OUT"
