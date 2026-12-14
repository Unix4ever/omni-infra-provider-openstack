#!/usr/bin/env bash
# Runs a throwaway Ubuntu VM under QEMU for DevStack.
#
# DevStack needs systemd, kernel modules (openvswitch for OVN, loop/dm for
# Cinder LVM, an iSCSI target) and a sudo-capable non-root user. CI runners
# are Kubernetes pods on Talos: no systemd, no way to load modules into the
# shared host kernel. A VM brings its own kernel and init, and all of
# DevStack's root access stays inside it.
#
# Networking is QEMU user-mode (slirp), no root needed:
#   - runner 127.0.0.1:{80,9292,9696} -> VM, so catalog URLs built from
#     HOST_IP=127.0.0.1 work identically on the runner and in the VM;
#   - runner 127.0.0.1:${SSH_PORT} -> VM:22.
# Nothing in the VM needs to reach Omni: the provider downloads the image and
# uploads it to Glance itself, and the e2e only waits for Nova ACTIVE.
#
# Usage:
#   vm.sh up   --workdir /tmp/devstack-vm   boot, wait for SSH + cloud-init
#   vm.sh down --workdir /tmp/devstack-vm   stop the VM
#
# After `up`, reach the VM with: ssh -F <workdir>/ssh_config devstack-vm
set -euo pipefail

UBUNTU_RELEASE="${DEVSTACK_VM_RELEASE:-noble}"
IMAGE_BASE_URL="https://cloud-images.ubuntu.com/${UBUNTU_RELEASE}/current"
IMAGE_NAME="${UBUNTU_RELEASE}-server-cloudimg-amd64.img"

# Sized for the Omni integration test: up to four Talos machines (2 vCPU,
# 2 GiB each; Nova does not overcommit RAM) on top of DevStack itself.
VM_CPUS="${DEVSTACK_VM_CPUS:-12}"
VM_MEMORY="${DEVSTACK_VM_MEMORY:-24G}"
VM_DISK="${DEVSTACK_VM_DISK:-120G}"
SSH_PORT="${DEVSTACK_VM_SSH_PORT:-2222}"

# Keystone, Nova, Placement, Cinder and (in current DevStack) Neutron and
# Glance are served by Apache on :80; 9292/9696 cover Glance/Neutron if they
# run standalone.
API_PORTS=(80 9292 9696)

usage() {
  echo "usage: vm.sh up|down --workdir <dir>" >&2
  exit 1
}

[[ $# -ge 1 ]] || usage
ACTION="$1"
shift

WORKDIR=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --workdir) WORKDIR="${2:?}" ; shift 2 ;;
    *) usage ;;
  esac
done

[[ -n "${WORKDIR}" ]] || usage

PIDFILE="${WORKDIR}/qemu.pid"

# QEMU runs unprivileged unless it cannot: /dev/kvm not writable, or the pod
# does not allow binding :80 without root.
# Root needs no sudo (and CI's root is not in sudoers); everyone else uses
# passwordless sudo.
if [[ "${EUID}" -eq 0 ]]; then
  SUDO=()
else
  SUDO=(sudo -n)
fi

qemu_sudo() {
  [[ "${EUID}" -eq 0 ]] && return 0

  local unprivileged_start

  unprivileged_start="$(cat /proc/sys/net/ipv4/ip_unprivileged_port_start 2>/dev/null || echo 1024)"

  if [[ "${unprivileged_start}" -gt 80 ]] || { [[ -e /dev/kvm ]] && [[ ! -w /dev/kvm ]]; }; then
    echo "sudo -n"
  fi
}

# find_qemu sets QEMU_BIN to a qemu-system-x86_64 that supports user-mode
# networking (`-netdev user`); custom builds without libslirp lack it, and the
# distro package in /usr/bin may sit behind one in /usr/local/bin.
find_qemu() {
  local candidate

  for candidate in "$(command -v qemu-system-x86_64 || true)" /usr/bin/qemu-system-x86_64; do
    [[ -x "${candidate}" ]] || continue

    if "${candidate}" -netdev help 2>/dev/null | grep -qx user; then
      QEMU_BIN="${candidate}"

      return 0
    fi
  done

  return 1
}

down() {
  [[ -e "${PIDFILE}" ]] || return 0

  # A QEMU started via sudo leaves a root-owned 0600 pidfile.
  local pid
  pid="$(cat "${PIDFILE}" 2>/dev/null || "${SUDO[@]}" cat "${PIDFILE}" 2>/dev/null || true)"

  if [[ -z "${pid}" ]]; then
    echo "devstack-vm: cannot read ${PIDFILE}" >&2

    return 1
  fi

  # The pidfile may belong to a root-owned QEMU; kill with sudo as a fallback.
  kill "${pid}" 2>/dev/null || "${SUDO[@]}" kill "${pid}" 2>/dev/null || true

  for _ in $(seq 1 30); do
    kill -0 "${pid}" 2>/dev/null || "${SUDO[@]}" kill -0 "${pid}" 2>/dev/null || break
    sleep 1
  done

  rm -f "${PIDFILE}" 2>/dev/null || "${SUDO[@]}" rm -f "${PIDFILE}" || true
}

up() {
  mkdir -p "${WORKDIR}"
  cd "${WORKDIR}"

  # --- host tools ------------------------------------------------------------
  local missing=()

  find_qemu || missing+=(qemu-system-x86)
  command -v qemu-img >/dev/null || missing+=(qemu-utils)
  command -v cloud-localds >/dev/null || missing+=(cloud-image-utils)

  if [[ ${#missing[@]} -gt 0 ]]; then
    echo "installing host packages: ${missing[*]}"
    "${SUDO[@]}" apt-get update -q
    "${SUDO[@]}" env DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends "${missing[@]}"
  fi

  if ! find_qemu; then
    echo "no qemu-system-x86_64 with user-mode networking found" >&2
    exit 1
  fi

  # --- base image (checksum-verified) ---------------------------------------
  if [[ ! -s "${IMAGE_NAME}" ]]; then
    curl -fsSL --retry 5 -o "${IMAGE_NAME}.tmp" "${IMAGE_BASE_URL}/${IMAGE_NAME}"
    curl -fsSL --retry 5 -o SHA256SUMS "${IMAGE_BASE_URL}/SHA256SUMS"

    local want got
    want="$(awk -v f="*${IMAGE_NAME}" '$2 == f {print $1}' SHA256SUMS)"
    got="$(sha256sum "${IMAGE_NAME}.tmp" | awk '{print $1}')"

    if [[ -z "${want}" || "${want}" != "${got}" ]]; then
      echo "checksum mismatch for ${IMAGE_NAME}: want '${want}', got '${got}'" >&2
      exit 1
    fi

    mv "${IMAGE_NAME}.tmp" "${IMAGE_NAME}"
  fi

  rm -f disk.qcow2
  qemu-img create -q -f qcow2 -F qcow2 -b "${IMAGE_NAME}" disk.qcow2 "${VM_DISK}"

  # --- cloud-init seed --------------------------------------------------------
  rm -f id_ed25519 id_ed25519.pub
  ssh-keygen -q -t ed25519 -N '' -C devstack-vm -f id_ed25519

  cat > meta-data <<EOF
instance-id: devstack-vm-$(date +%s)
local-hostname: devstack
EOF

  cat > user-data <<EOF
#cloud-config
users:
  - name: stack
    shell: /bin/bash
    sudo: ALL=(ALL) NOPASSWD:ALL
    lock_passwd: true
    ssh_authorized_keys:
      - $(cat id_ed25519.pub)
package_update: true
packages:
  - jq
EOF

  cloud-localds seed.iso user-data meta-data

  # --- boot -------------------------------------------------------------------
  local accel=tcg cpu=max

  if [[ -e /dev/kvm ]]; then
    accel=kvm
    cpu=host
  fi

  local hostfwd="hostfwd=tcp:127.0.0.1:${SSH_PORT}-:22"

  for port in "${API_PORTS[@]}"; do
    hostfwd+=",hostfwd=tcp:127.0.0.1:${port}-:${port}"
  done

  local sudo_cmd
  sudo_cmd="$(qemu_sudo)"

  echo "devstack-vm: ${UBUNTU_RELEASE}, ${VM_CPUS} vCPU, ${VM_MEMORY} RAM, ${VM_DISK} disk, accel=${accel}${sudo_cmd:+ (via sudo)}"

  # shellcheck disable=SC2086 # sudo_cmd is intentionally word-split (empty or "sudo -n")
  ${sudo_cmd} "${QEMU_BIN}" \
    -name devstack-vm \
    -machine "q35,accel=${accel}" \
    -cpu "${cpu}" \
    -smp "${VM_CPUS}" \
    -m "${VM_MEMORY}" \
    -drive "file=disk.qcow2,if=virtio,cache=unsafe,discard=unmap" \
    -drive "file=seed.iso,if=virtio,format=raw,readonly=on" \
    -netdev "user,id=net0,${hostfwd}" \
    -device virtio-net-pci,netdev=net0 \
    -display none \
    -serial "file:${WORKDIR}/console.log" \
    -pidfile "${PIDFILE}" \
    -daemonize

  cat > ssh_config <<EOF
Host devstack-vm
  HostName 127.0.0.1
  Port ${SSH_PORT}
  User stack
  IdentityFile ${WORKDIR}/id_ed25519
  IdentitiesOnly yes
  StrictHostKeyChecking no
  UserKnownHostsFile /dev/null
  LogLevel ERROR
  ServerAliveInterval 30
EOF

  # --- wait for SSH, then cloud-init -----------------------------------------
  for _ in $(seq 1 60); do
    if ssh -F ssh_config -o ConnectTimeout=5 devstack-vm true 2>/dev/null; then
      break
    fi

    sleep 5
  done

  if ! ssh -F ssh_config -o ConnectTimeout=5 devstack-vm true 2>/dev/null; then
    echo "devstack-vm: SSH did not come up; console tail:" >&2
    tail -n 50 console.log >&2 || true
    exit 1
  fi

  # `cloud-init status --wait` exits 2 on recoverable warnings, so gate on
  # what install.sh actually needs instead: jq installed.
  if ! ssh -F ssh_config devstack-vm \
    'cloud-init status --wait >/dev/null || true; cloud-init status --long || true; command -v jq >/dev/null'; then
    echo "devstack-vm: cloud-init did not finish provisioning (jq missing)" >&2
    exit 1
  fi

  echo "devstack-vm: ready"
}

case "${ACTION}" in
  up) up ;;
  down) down ;;
  *) usage ;;
esac
