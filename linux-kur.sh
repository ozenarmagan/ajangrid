#!/usr/bin/env bash
# AjanGrid — Ubuntu/Debian için derle ve kur.
# Kullanım (repo klasöründe):   bash linux-kur.sh
# Ne yapar:
#   1. Gerekli sistem paketlerini kurar (Node.js 22 yoksa onu da)
#   2. Uygulamayı derler ve .deb paketini kurar
#   3. Oturum açılınca AjanGrid'i arka planda (tepside) başlatır
set -euo pipefail
cd "$(dirname "$0")"

say() { printf '\n\033[1;35m▸ %s\033[0m\n' "$1"; }

if [ "$(id -u)" -eq 0 ]; then
  echo "Bu betiği root olarak değil, normal kullanıcınla çalıştır (gerekince sudo sorar)."
  exit 1
fi

say "Sistem paketleri"
sudo apt-get update -qq
# gnome-keyring + libsecret: API anahtarları ve Telegram anahtarı şifreli saklansın diye
# (Electron'un diğer kütüphaneleri .deb kurulurken apt tarafından otomatik gelir)
sudo apt-get install -y -qq git curl ca-certificates gnome-keyring libsecret-1-0

need_node=1
if command -v node >/dev/null 2>&1; then
  major="$(node -p 'process.versions.node.split(".")[0]')"
  [ "$major" -ge 20 ] && need_node=0
fi
if [ "$need_node" -eq 1 ]; then
  say "Node.js 22 kuruluyor"
  curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
  sudo apt-get install -y -qq nodejs
fi
echo "Node $(node -v)"

say "Paketler indiriliyor"
npm ci --no-audit --no-fund

say "Derleniyor (.deb)"
npm run build
npx electron-builder --linux deb --x64

deb="$(ls -t dist/*.deb | head -1)"
say "Kuruluyor: $deb"
sudo apt-get install -y "./$deb"

say "Oturum açılınca otomatik başlatma"
mkdir -p "$HOME/.config/autostart"
cat >"$HOME/.config/autostart/ajangrid.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=AjanGrid
Comment=Yönetici + alt ajan orkestrasyonu (arka planda)
Exec=ajangrid --hidden
Icon=ajangrid
X-GNOME-Autostart-enabled=true
Terminal=false
EOF

cat <<'EOF'

✓ Hazır.

  • Uygulamalar menüsünden "AjanGrid"i aç ya da terminale: ajangrid
  • Pencereyi kapatınca uygulama kapanmaz, tepside çalışmaya devam eder.
    Tamamen kapatmak için tepsi simgesi → Çıkış.
  • Oturum açılınca arka planda kendiliğinden başlar (zamanlanmış hedefler
    ve Telegram botu için). Kapatmak istersen:
      rm ~/.config/autostart/ajangrid.desktop

Sunucu gibi 7/24 çalışacaksa:
  • Otomatik giriş: Ayarlar → Kullanıcılar → Otomatik oturum aç
  • Uyku kapalı:   sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
  • Kapak kapanınca uyumasın: /etc/systemd/logind.conf → HandleLidSwitch=ignore
    ardından: sudo systemctl restart systemd-logind
EOF
