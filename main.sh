#!/bin/bash

if [ "$EUID" -ne 0 ]; then
    echo "Run with sudo: sudo ./main.sh"
    exit 1
fi

USER_HOME=$(getent passwd "${SUDO_USER:-root}" | cut -d: -f6)
REPORT="$USER_HOME/Desktop/audit.txt"
mkdir -p "$(dirname "$REPORT")"
: > "$REPORT"

chmod 644 /etc/passwd /etc/group
chmod 640 /etc/shadow /etc/gshadow
chown root:shadow /etc/shadow /etc/gshadow

apt update
apt install -y ufw
ufw default deny incoming
ufw default allow outgoing
ufw --force enable

read -r -p "Other ports/services to allow in UFW (space-separated, e.g. 80 443 samba, or blank): " extra_ports
for port in $extra_ports; do
    ufw allow "$port"
done

read -r -p "Is ssh required by the readme? [y/n]: " ssh_req
if [[ "$ssh_req" =~ ^[Yy]$ ]]; then
    apt install -y openssh-server
    ufw allow ssh
    mkdir -p /etc/ssh/sshd_config.d
    cat << 'EOF' > /etc/ssh/sshd_config.d/00-hardening.conf
PermitRootLogin no
PermitEmptyPasswords no
MaxAuthTries 3
X11Forwarding no
IgnoreRhosts yes
HostbasedAuthentication no
LoginGraceTime 30
EOF
    if sshd -t; then
        systemctl restart ssh 2>/dev/null || systemctl restart sshd 2>/dev/null
        echo "ur good"
    else
        echo "bad news bro"
    fi
else
    systemctl stop ssh sshd 2>/dev/null
    systemctl disable ssh sshd 2>/dev/null
    ufw delete allow ssh 2>/dev/null
    echo "ssh obliterated"
fi

rogue=$(awk -F: '$3 == 0 && $1 != "root" {print $1}' /etc/passwd)
if [ -n "$rogue" ]; then
    echo "found a cheeky little backdoor: $rogue."
    for r_user in $rogue; do
        passwd -l "$r_user" 2>/dev/null
        pkill -9 -u "$r_user" 2>/dev/null
        if ! userdel -f "$r_user" 2>/dev/null; then
            sed -i "/^${r_user}:/d" /etc/passwd /etc/shadow
        fi
        echo "ripped out $r_user's organs"
    done
    read -r -p "press enter to continue"
fi

empty_pw=$(awk -F: '$2 == "" {print $1}' /etc/shadow)
if [ -n "$empty_pw" ]; then
    echo "WARNING: ACCOUNTS WITH EMPTY PASSWORDS"
    echo "$empty_pw"
    read -r -p "press enter to continue"
fi

sneaky_users=$(awk -F: '$3 < 1000 && $1 != "root" && $7 ~ /(bash|sh|zsh|dash)$/ {print $1 " (UID: " $3 ", Shell: " $7 ")"}' /etc/passwd)
if [ -n "$sneaky_users" ]; then
    echo "WARNING: UID < 1000 WITH LOGIN SHELL"
    echo "$sneaky_users"
    read -r -p "press enter to continue"
fi

for user in $(awk -F: '$3 >= 1000 && $1 != "nobody" {print $1}' /etc/passwd); do
    if [ "$user" == "$SUDO_USER" ]; then
        continue
    fi
    read -r -p "User: $user ($(id -nG "$user")) -> [a] keep, [s] sudo, [u] demote, [p] reset pw, [r] remove: " choice
    case "$choice" in
        s) usermod -aG sudo "$user" ;;
        u) deluser "$user" sudo 2>/dev/null; deluser "$user" adm 2>/dev/null ;;
        p) echo "$user:Cyb3rP@triot!2026" | chpasswd && echo "reset $user password" ;;
        r) pkill -9 -u "$user" 2>/dev/null; userdel -rf "$user" 2>/dev/null ;;
        *) ;;
    esac
done

{
    echo "MEDIA & ARCHIVE FILES"
    find /home /tmp /root /var/tmp -type f \( -iname "*.mp3" -o -iname "*.mp4" -o -iname "*.mov" -o -iname "*.mkv" -o -iname "*.avi" -o -iname "*.flac" -o -iname "*.wav" -o -iname "*.ogg" -o -iname "*.jpg" -o -iname "*.png" -o -iname "*.zip" -o -iname "*.tar.gz" -o -iname "*.7z" \) 2>/dev/null
} >> "$REPORT"

{
    echo -e "\nPOTENTIAL HACKING / PROHIBITED TOOLS"
    dpkg -l 2>/dev/null | grep -iE 'hydra|john|nmap|zenmap|wireshark|netcat|ncat|ophcrack|aircrack|metasploit|nikto|kismet|ettercap|tcpdump|telnet|rsh-server|vsftpd|samba|apache2|nginx|mysql|postgresql'
} >> "$REPORT"

{
    echo -e "\nSUID BINARIES"
    find / -perm -4000 -type f 2>/dev/null
} >> "$REPORT"

chmod 600 /etc/crontab
{
    echo -e "\n/etc/crontab"
    grep -vE '^#|^$' /etc/crontab
    echo -e "\n/etc/cron.d & /etc/cron.*"
    ls -la /etc/cron.d /etc/cron.hourly /etc/cron.daily /etc/cron.weekly /etc/cron.monthly 2>/dev/null
    echo -e "\nuser crontabs"
    for u in $(cut -f1 -d: /etc/passwd); do
        user_cron=$(crontab -u "$u" -l 2>/dev/null | grep -vE '^#|^$')
        if [ -n "$user_cron" ]; then
            echo "--- (User: $u) ---"
            echo "$user_cron"
        fi
    done
} >> "$REPORT"

chown "${SUDO_USER:-root}:${SUDO_USER:-root}" "$REPORT"
echo "check $REPORT for audits"

cp /etc/sysctl.conf /etc/sysctl.conf.bak
mkdir -p /etc/sysctl.d
cat << 'EOF' > /etc/sysctl.d/99-hardening.conf
net.ipv4.ip_forward = 0
net.ipv6.conf.all.forwarding = 0
net.ipv4.tcp_syncookies = 1
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.icmp_echo_ignore_broadcasts = 1
net.ipv4.icmp_ignore_bogus_error_responses = 1
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0
net.ipv6.conf.all.accept_source_route = 0
net.ipv6.conf.default.accept_source_route = 0
net.ipv4.conf.all.log_martians = 1
net.ipv4.conf.default.log_martians = 1
kernel.randomize_va_space = 2
kernel.dmesg_restrict = 1
kernel.kptr_restrict = 2
kernel.yama.ptrace_scope = 1
fs.protected_hardlinks = 1
fs.protected_symlinks = 1
fs.suid_dumpable = 0
EOF
sysctl --system

if [ -d /etc/lightdm ]; then
    mkdir -p /etc/lightdm/lightdm.conf.d
    cat << 'EOF' > /etc/lightdm/lightdm.conf.d/50-no-guest.conf
[Seat:*]
allow-guest=false
autologin-user=
EOF
fi

if [ -f /etc/gdm3/custom.conf ]; then
    sed -i 's/^AutomaticLoginEnable.*/AutomaticLoginEnable = false/' /etc/gdm3/custom.conf
fi

sed -i 's/^PASS_MAX_DAYS.*/PASS_MAX_DAYS\t90/' /etc/login.defs
sed -i 's/^PASS_MIN_DAYS.*/PASS_MIN_DAYS\t7/' /etc/login.defs
sed -i 's/^PASS_WARN_AGE.*/PASS_WARN_AGE\t14/' /etc/login.defs

for user in $(awk -F: '$3 >= 1000 && $1 != "nobody" {print $1}' /etc/passwd); do
    chage -M 90 -m 7 -W 14 "$user"
done

if [ -n "$SUDO_USER" ] && id -nG "$SUDO_USER" | grep -qw "sudo"; then
    passwd -l root >/dev/null 2>&1
fi

sed -i 's/\bnullok\b//g' /etc/pam.d/common-auth

DEBIAN_FRONTEND=noninteractive apt install -y libpam-pwquality
cat << 'EOF' > /etc/security/pwquality.conf
minlen = 12
dcredit = -1
ucredit = -1
lcredit = -1
ocredit = -1
enforce_for_root
EOF

DEBIAN_FRONTEND=noninteractive apt install -y unattended-upgrades
dpkg-reconfigure -f noninteractive unattended-upgrades

if [ -n "$SUDO_USER" ] && command -v gsettings >/dev/null 2>&1; then
    sudo -u "$SUDO_USER" dbus-launch gsettings set com.linuxmint.updates auto-update-cinnamon-spices true 2>/dev/null
    sudo -u "$SUDO_USER" dbus-launch gsettings set com.linuxmint.updates auto-update-flatpaks true 2>/dev/null
    sudo -u "$SUDO_USER" dbus-launch gsettings set com.linuxmint.updates autorefresh-hours 2 2>/dev/null
    sudo -u "$SUDO_USER" dbus-launch gsettings set com.linuxmint.updates refresh-days 1 2>/dev/null
fi

read -r -p "Packages to hold before upgrade (space-separated, or blank): " hold_pkgs
for pkg in $hold_pkgs; do
    apt-mark hold "$pkg"
done

read -r -p "Run full apt upgrade, flatpak update, and autoremove now? [y/n]: " do_upgrade
if [[ "$do_upgrade" =~ ^[Yy]$ ]]; then
    DEBIAN_FRONTEND=noninteractive apt full-upgrade -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold"
    DEBIAN_FRONTEND=noninteractive apt autoremove -y
    if command -v flatpak >/dev/null 2>&1; then
        flatpak update -y
    fi
fi
