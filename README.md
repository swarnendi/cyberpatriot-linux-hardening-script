# CyberPatriot Linux Hardening

A Bash script for automating Linux security hardening and auditing during CyberPatriot competitions.

Designed primarily for Debian-based distributions using APT, particularly Ubuntu and Linux Mint.

## Features

- **Firewall:** Configures UFW with customizable allowed ports.
- **SSH Security:** Hardens SSH or disables it if it isn't required.
- **User Management:** Identifies suspicious accounts and allows user privilege changes.
- **Password Security:** Checks for empty passwords and configures password policies.
- **System Auditing:** Reports potentially prohibited files, installed software, and SUID binaries.
- **Cron Auditing:** Collects scheduled tasks and user crontabs.
- **Kernel Hardening:** Applies security-focused sysctl settings.
- **Login Security:** Disables guest and automatic login configurations where supported.
- **Automatic Updates:** Configures unattended upgrades and offers package maintenance.

## Requirements

- Debian-based Linux distribution
- Bash
- Root privileges
- APT package manager

Some features depend on the installed services and desktop environment.

## Usage

Clone the repository:

```bash
git clone https://github.com/swarnendi/cyberpatriot-linux-hardening-script.git
cd cyberpatriot-linux-hardening-script
```

Make the script executable and run it:

```bash
chmod +x main.sh
sudo ./main.sh
```

The script uses interactive prompts for competition-specific decisions.

## Audit Report

The script generates an audit report at:

```text
~/Desktop/audit.txt
```

The report includes:
- Potentially prohibited media and archive files
- Installed software matching selected package names
- SUID binaries
- System cron jobs and user crontabs

Review the findings manually against the official competition README.

## Important Notes

- Read the competition instructions before making system changes.
- Verify required services, authorized users, and permitted software.
- Review account changes carefully.
- Back up important configuration files before execution.
- Some operations can affect system functionality or user access.

## Disclaimer

This is an independent CyberPatriot preparation project and is not officially affiliated with CyberPatriot.

Use only on systems you own or are authorized to administer.
