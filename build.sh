#!/bin/bash
# MTcore 0.1 - tạo file ISO dựa trên Debian 13 (trixie), máy 64-bit
# Chạy trong Terminal của VS Code (cần Docker):
#   docker run --rm --privileged -v "${PWD}:/out" debian:trixie bash /out/build.sh
set -euo pipefail

[ -f /.dockerenv ] || { echo "Hãy chạy bằng lệnh docker ghi ở đầu file."; exit 1; }

apt-get update
apt-get install -y live-build debootstrap debian-archive-keyring ca-certificates

rm -rf /build && mkdir -p /build && cd /build

MIRROR=http://deb.debian.org/debian/

lb config \
  --mode debian \
  --distribution trixie \
  --architectures amd64 \
  --linux-flavours amd64 \
  --archive-areas "main contrib non-free non-free-firmware" \
  --mirror-bootstrap "$MIRROR" \
  --mirror-chroot "$MIRROR" \
  --mirror-binary "$MIRROR" \
  --security true \
  --updates true \
  --backports false \
  --apt-source-archives false \
  --firmware-chroot false \
  --firmware-binary false \
  --debian-installer none \
  --binary-images iso-hybrid \
  --bootloaders "grub-pc,grub-efi" \
  --iso-volume MTCORE \
  --bootappend-live "boot=live components quiet splash username=mt hostname=mtcore locales=vi_VN.UTF-8 timezone=Asia/Ho_Chi_Minh"

# ---------- Danh sách gói ----------
mkdir -p config/package-lists
cat > config/package-lists/mtcore.list.chroot <<'EOF'
live-boot
live-config
live-config-systemd
user-setup
sudo
locales
xorg
xfce4
xfce4-terminal
lightdm
network-manager-gnome
firefox-esr
mousepad
python3
python3-tk
plymouth
plymouth-themes
imagemagick
fonts-dejavu
calamares
calamares-settings-debian
firmware-linux-free
firmware-misc-nonfree
firmware-iwlwifi
firmware-realtek
EOF

ROOT=config/includes.chroot
mkdir -p $ROOT/usr/local/bin $ROOT/usr/share/applications $ROOT/usr/share/mtcore \
         $ROOT/usr/share/plymouth/themes/mtcore $ROOT/etc/skel/Desktop \
         $ROOT/etc/xdg/autostart $ROOT/etc/default/grub.d

# ---------- Lệnh MTcore ----------
cat > $ROOT/usr/local/bin/mthelp <<'EOF'
#!/bin/sh
echo "Lệnh của MTcore:"
echo "  mthelp    - xem trợ giúp"
echo "  mtfetch   - logo và thông tin máy"
echo "  mtinfo    - ổ đĩa, RAM, mạng"
echo "  mtupdate  - cập nhật danh sách gói"
echo "  mtclean   - dọn bộ nhớ đệm gói"
EOF

cat > $ROOT/usr/local/bin/mtfetch <<'EOF'
#!/bin/sh
printf '\033[36m'
cat <<'LOGO'
  __  __ _____
 |  \/  |_   _|___ ___  _ _ ___
 | |\/| | | |/ __/ _ \| '_/ -_)
 |_|  |_| |_|\___\___/|_| \___|
LOGO
printf '\033[0m'
echo "Hệ điều hành : MTcore 0.1 (nền Debian $(cat /etc/debian_version))"
echo "Nhân         : Linux $(uname -r)"
echo "Người dùng   : $(whoami)@$(hostname)"
echo "Đã chạy      : $(uptime -p)"
EOF

cat > $ROOT/usr/local/bin/mtinfo <<'EOF'
#!/bin/sh
echo "== Ổ đĩa =="; df -h /
echo "== RAM ==";   free -h
echo "== Mạng ==";  ip -brief address
EOF

cat > $ROOT/usr/local/bin/mtupdate <<'EOF'
#!/bin/sh
sudo apt-get update
EOF

cat > $ROOT/usr/local/bin/mtclean <<'EOF'
#!/bin/sh
sudo apt-get clean && echo "Đã dọn xong."
EOF

# ---------- App MT Center ----------
cat > $ROOT/usr/local/bin/mt-center <<'EOF'
#!/usr/bin/env python3
import platform
import subprocess
import tkinter as tk

BG, FG, CYAN = "#070b14", "#d8e6f3", "#4de3ff"

root = tk.Tk()
root.title("MT Center")
root.geometry("420x430")
root.configure(bg=BG)

tk.Label(root, text="MTCORE", font=("DejaVu Sans Mono", 26), bg=BG, fg=CYAN).pack(pady=(24, 4))
tk.Label(root, text=f"Nhân Linux {platform.release()}", bg=BG, fg=FG).pack(pady=(0, 16))

apps = [
    ("Tệp", ["thunar"]),
    ("Terminal", ["xfce4-terminal"]),
    ("Trình duyệt", ["firefox-esr"]),
    ("Ghi chú", ["mousepad"]),
    ("Game Rắn", ["mt-snake"]),
    ("Cài vào ổ cứng", ["install-debian"]),
]
for name, cmd in apps:
    tk.Button(root, text=name, width=24, bg="#0c1423", fg=FG,
              activebackground=CYAN, relief="flat",
              command=lambda c=cmd: subprocess.Popen(c)).pack(pady=4)

root.mainloop()
EOF

# ---------- Game Rắn ----------
cat > $ROOT/usr/local/bin/mt-snake <<'EOF'
#!/usr/bin/env python3
import random
import tkinter as tk

SIZE, COLS, ROWS = 20, 30, 22

root = tk.Tk()
root.title("MT Snake")
root.resizable(False, False)
canvas = tk.Canvas(root, width=COLS * SIZE, height=ROWS * SIZE,
                   bg="#070b14", highlightthickness=0)
canvas.pack()

state = {}

def new_food():
    free = [(x, y) for x in range(COLS) for y in range(ROWS) if (x, y) not in state["snake"]]
    return random.choice(free)

def reset():
    state.update(snake=[(5, 10), (4, 10), (3, 10)], dir=(1, 0), next=(1, 0), over=False)
    state["food"] = new_food()
    step()

def cell(pos, color):
    x, y = pos
    canvas.create_rectangle(x * SIZE + 1, y * SIZE + 1, (x + 1) * SIZE - 1,
                            (y + 1) * SIZE - 1, fill=color, width=0)

def step():
    state["dir"] = state["next"]
    head = state["snake"][0]
    new = (head[0] + state["dir"][0], head[1] + state["dir"][1])
    eat = new == state["food"]
    body = state["snake"] if eat else state["snake"][:-1]
    if not (0 <= new[0] < COLS and 0 <= new[1] < ROWS) or new in body:
        state["over"] = True
        canvas.create_text(COLS * SIZE / 2, ROWS * SIZE / 2, fill="#ff7dbb",
                           font=("DejaVu Sans Mono", 18), text="Thua rồi! Bấm phím cách")
        return
    state["snake"] = [new] + body
    if eat:
        state["food"] = new_food()
    canvas.delete("all")
    cell(state["food"], "#ff4fa3")
    for part in state["snake"]:
        cell(part, "#4de3ff")
    canvas.create_text(8, 8, anchor="nw", fill="#d8e6f3",
                       text=f"Điểm: {len(state['snake']) - 3}")
    root.after(110, step)

def key(event):
    moves = {"Up": (0, -1), "Down": (0, 1), "Left": (-1, 0), "Right": (1, 0)}
    if event.keysym == "space" and state["over"]:
        reset()
    elif event.keysym in moves:
        dx, dy = moves[event.keysym]
        if (dx, dy) != (-state["dir"][0], -state["dir"][1]):
            state["next"] = (dx, dy)

root.bind("<Key>", key)
reset()
root.mainloop()
EOF

# ---------- Biểu tượng trên màn hình ----------
for item in "mt-center:MT Center:utilities-system-monitor" "mt-snake:MT Snake:applications-games"; do
  IFS=: read -r cmd name icon <<< "$item"
  cat > $ROOT/usr/share/applications/$cmd.desktop <<EOF
[Desktop Entry]
Type=Application
Name=$name
Exec=$cmd
Icon=$icon
Categories=Utility;
EOF
  cp $ROOT/usr/share/applications/$cmd.desktop $ROOT/etc/skel/Desktop/
done

# ---------- Hình nền ----------
cat > $ROOT/usr/local/bin/mt-wallpaper <<'EOF'
#!/bin/sh
sleep 3
for mon in $(xrandr | awk '/ connected/{print $1}'); do
  base="/backdrop/screen0/monitor$mon/workspace0"
  xfconf-query -c xfce4-desktop -p "$base/last-image" --create -t string -s /usr/share/mtcore/wallpaper.png
  xfconf-query -c xfce4-desktop -p "$base/image-style" --create -t int -s 5
done
EOF

cat > $ROOT/etc/xdg/autostart/mt-wallpaper.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=MT Wallpaper
Exec=mt-wallpaper
EOF

# ---------- Boot animation (Plymouth) ----------
cat > $ROOT/usr/share/plymouth/themes/mtcore/mtcore.plymouth <<'EOF'
[Plymouth Theme]
Name=MTcore
Description=MTcore boot animation
ModuleName=script

[script]
ImageDir=/usr/share/plymouth/themes/mtcore
ScriptFile=/usr/share/plymouth/themes/mtcore/mtcore.script
EOF

cat > $ROOT/usr/share/plymouth/themes/mtcore/mtcore.script <<'EOF'
Window.SetBackgroundTopColor(0.027, 0.043, 0.078);
Window.SetBackgroundBottomColor(0.027, 0.043, 0.078);

logo_image = Image("logo.png");
logo = Sprite(logo_image);
logo.SetX(Window.GetWidth() / 2 - logo_image.GetWidth() / 2);
logo.SetY(Window.GetHeight() / 2 - logo_image.GetHeight() / 2);

segment = Image("segment.png");
for (i = 0; i < 8; i++) {
    bar[i] = Sprite(segment);
    bar[i].SetX(Window.GetWidth() / 2 - 165 + i * 42);
    bar[i].SetY(Window.GetHeight() / 2 + logo_image.GetHeight() / 2 + 40);
    bar[i].SetOpacity(0.2);
}

tick = 0;
fun refresh() {
    tick++;
    active = Math.Int(tick / 5) % 8;
    for (i = 0; i < 8; i++) {
        if (i == active)
            bar[i].SetOpacity(1);
        else
            bar[i].SetOpacity(0.2);
    }
}
Plymouth.SetRefreshFunction(refresh);
EOF

# ---------- GRUB cho máy đã cài ----------
cat > $ROOT/etc/default/grub.d/mtcore.cfg <<'EOF'
GRUB_DISTRIBUTOR="MTcore"
GRUB_BACKGROUND="/usr/share/mtcore/wallpaper.png"
GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"
EOF

# ---------- Vẽ logo, bật giao diện khởi động ----------
mkdir -p config/hooks/normal
cat > config/hooks/normal/9000-mtcore.hook.chroot <<'EOF'
#!/bin/sh
set -e
T=/usr/share/plymouth/themes/mtcore
FONT=/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf

convert -size 300x300 xc:none -fill none -strokewidth 3 \
  -stroke '#4de3ff' -draw "polygon 150,30 254,90 254,210 150,270 46,210 46,90" \
  -stroke '#ff4fa3' -strokewidth 6 -draw "polyline 100,200 100,105 150,155 200,105 200,200" \
  $T/logo.png

convert -size 36x5 xc:'#4de3ff' $T/segment.png

convert -size 1920x1080 xc:'#070b14' \
  \( $T/logo.png -resize 360x360 \) -gravity center -composite \
  -font $FONT -pointsize 48 -fill '#d8e6f3' -gravity center -annotate +0+260 'M T C O R E' \
  /usr/share/mtcore/wallpaper.png

sed -i 's/^# *vi_VN.UTF-8 UTF-8/vi_VN.UTF-8 UTF-8/' /etc/locale.gen
locale-gen

plymouth-set-default-theme mtcore
update-initramfs -u
EOF

chmod +x $ROOT/usr/local/bin/* $ROOT/etc/skel/Desktop/*.desktop config/hooks/normal/*.hook.chroot

# ---------- Tạo ISO ----------
lb build

ISO=$(ls ./*.iso | head -n 1)
cp "$ISO" /out/MTcore-0.1-amd64.iso
echo "XONG: MTcore-0.1-amd64.iso nằm trong thư mục của bạn."
