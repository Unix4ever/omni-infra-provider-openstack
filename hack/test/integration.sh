#!/bin/bash

# Integration test: Omni's own integration test suite against this provider,
# the same way omni-infra-provider-proxmox runs it.
#
# - DevStack runs inside a throwaway QEMU VM (scripts/devstack/vm.sh): the CI
#   runner is a Kubernetes pod without systemd or loadable kernel modules.
#   The VM's API ports are forwarded to the runner's 127.0.0.1.
# - Omni runs on the runner (host network) and advertises SideroLink and the
#   machine API on 10.0.2.2, the runner as seen from the VM's user-mode
#   network, so Talos machines booted by Nova inside DevStack can join it.
# - omni-integration-test drives the auto-provision scaling suite through the
#   provider.
#
# Expects the provider binary to be built already (make omni-infra-provider-openstack),
# which the run-integration-test make target depends on.
#
# Needs IMAGE_FACTORY_ENTERPRISE_<ENV>_TOKEN (from .secrets.yaml in CI).
#
# No `set -x`: the image factory token and service account keys pass through
# this script.

set -euo pipefail

TMP="/tmp/openstack-e2e"
mkdir -p "${TMP}"

# Settings.

TALOS_VERSION=${TALOS_VERSION:-1.13.2}
K8S_VERSION=${K8S_VERSION:-1.35.0}
OMNI_VERSION=${OMNI_VERSION:-latest}
IMAGE_FACTORY_ENTERPRISE_ENV=${IMAGE_FACTORY_ENTERPRISE_ENV:-staging} # staging or prod, selects the enterprise factory and its token

case "${IMAGE_FACTORY_ENTERPRISE_ENV}" in
  staging) IMAGE_FACTORY_URL=https://factory-enterprise.staging.talos.dev ;;
  prod) IMAGE_FACTORY_URL=https://factory.siderolabs.com ;;
  *)
    echo "unknown image factory enterprise environment: ${IMAGE_FACTORY_ENTERPRISE_ENV}" >&2
    exit 1
    ;;
esac

IMAGE_FACTORY_TOKEN_VAR="IMAGE_FACTORY_ENTERPRISE_${IMAGE_FACTORY_ENTERPRISE_ENV^^}_TOKEN"
IMAGE_FACTORY_TOKEN="${!IMAGE_FACTORY_TOKEN_VAR:?${IMAGE_FACTORY_TOKEN_VAR} must be set}"

OMNI_IMAGE="ghcr.io/siderolabs/omni:${OMNI_VERSION}"
OMNI_INTEGRATION_TEST_IMAGE="ghcr.io/siderolabs/omni-integration-test:${OMNI_VERSION}"

ARTIFACTS=_out
JOIN_TOKEN=testonly
CLOUD_NAME=devstack-e2e
DEVSTACK_VM_DIR=${DEVSTACK_VM_DIR:-/tmp/devstack-vm}
DEVSTACK_DIR=/opt/devstack-e2e # workdir inside the VM
PROVIDER_BIN="${ARTIFACTS}/omni-infra-provider-openstack-linux-amd64"
# SideroLink WireGuard (UDP). Keep it below the kernel's ephemeral port range
# (32768-60999): QEMU's user-mode network opens a host UDP socket on a random
# ephemeral port for every guest flow (DNS, NTP), and one of them can grab
# Omni's port before Omni starts ("bind: address already in use").
SIDEROLINK_PORT=${SIDEROLINK_PORT:-20180}

# The runner as seen from inside the DevStack VM (QEMU user-mode network); it
# maps to the runner's loopback, where Omni listens.
OMNI_ADVERTISED_HOST=10.0.2.2
OMNI_ENDPOINT=https://localhost:8099

# Machine class provider data (internal/pkg/provider/data/schema.json):
# "talos" flavor and the "private" network are set up by scripts/devstack/install.sh.
PROVIDER_DATA='flavor: talos, network: private, disk_size: 10, architecture: amd64'

if [[ ! -x "${PROVIDER_BIN}" ]]; then
  echo "${PROVIDER_BIN} not found, run 'make omni-infra-provider-openstack' first" >&2
  exit 1
fi

# Registry mirrors (CI only): the Talos machines pull through the cluster's
# pull-through caches; they are reachable via the VM's NAT and the runner.

REGISTRY_MIRROR_FLAGS=()

if [[ "${CI:-false}" == "true" ]]; then
  for registry in docker.io k8s.gcr.io quay.io gcr.io ghcr.io registry.k8s.io; do
    service="registry-${registry//./-}.ci.svc"
    addr=$(python3 -c "import socket; print(socket.gethostbyname('${service}'))")

    REGISTRY_MIRROR_FLAGS+=("--registry-mirror=${registry}=http://${addr}:5000")
  done
elif [[ -n "${REGISTRY_MIRROR_FLAGS_LOCAL:-}" ]]; then
  read -r -a REGISTRY_MIRROR_FLAGS <<<"${REGISTRY_MIRROR_FLAGS_LOCAL}"
fi

# Talos guest consoles are the only view into a machine that stopped talking
# to Omni. Servers get deleted as the test scales down, so snapshot every
# server's console into ${TMP}/console-<server>.log periodically.

function save_consoles() {
  [[ -s "${DEVSTACK_VM_DIR}/ssh_config" ]] || return 0

  local servers id name

  servers="$(ssh -F "${DEVSTACK_VM_DIR}/ssh_config" -o ConnectTimeout=5 devstack-vm \
    "OS_CLOUD=${CLOUD_NAME} OS_CLIENT_CONFIG_FILE=~/${CLOUD_NAME}-clouds.yaml /opt/stack/data/venv/bin/openstack server list -f value -c ID -c Name" 2>/dev/null)" || return 0

  while read -r id name; do
    [[ -n "${id}" ]] || continue

    ssh -F "${DEVSTACK_VM_DIR}/ssh_config" -o ConnectTimeout=5 devstack-vm \
      "OS_CLOUD=${CLOUD_NAME} OS_CLIENT_CONFIG_FILE=~/${CLOUD_NAME}-clouds.yaml /opt/stack/data/venv/bin/openstack console log show ${id}" \
      > "${TMP}/console-${name}.log.tmp" 2>&1 && mv "${TMP}/console-${name}.log.tmp" "${TMP}/console-${name}.log"
  done <<<"${servers}"
}

function cleanup() {
  docker logs omni > "${TMP}/omni.log" 2>&1 || true

  pkill -f "${PROVIDER_BIN}" || true

  [[ -n "${CONSOLE_WATCHER_PID:-}" ]] && kill "${CONSOLE_WATCHER_PID}" 2>/dev/null || true
  save_consoles || true

  # KEEP_VM=true leaves DevStack (and its Talos servers) running for local
  # debugging; stop it with: scripts/devstack/vm.sh down --workdir ${DEVSTACK_VM_DIR}
  if [[ "${KEEP_VM:-false}" == "true" ]]; then
    echo "KEEP_VM=true: DevStack VM left running (ssh -F ${DEVSTACK_VM_DIR}/ssh_config devstack-vm)"
  else
    scripts/devstack/vm.sh down --workdir "${DEVSTACK_VM_DIR}" || true
  fi

  docker rm -f omni vault-dev >/dev/null 2>&1 || true

  # _out/omni holds files written by the Omni container as root; delete via a
  # throwaway container so the host user doesn't need sudo.
  docker run --rm -v "$(pwd)/_out:/data" alpine rm -rf /data/omni || true

  # In CI we run via `sudo -E`, so _out ends up root-owned. Hand it back to the
  # invoking user so subsequent non-root steps (artifact upload) can write into it.
  if [[ -n "${SUDO_UID:-}" ]]; then
    docker run --rm -v "$(pwd)/_out:/data" alpine chown -R "${SUDO_UID}:${SUDO_GID:-${SUDO_UID}}" /data || true
  fi

  # QEMU runs as root (CI uses `sudo -E`, local runs may use `sudo -n`) and
  # creates the serial console log 0600, which the non-root artifact upload
  # step cannot read. Make the logs it uploads world-readable.
  local logs=("${TMP}"/*.log "${DEVSTACK_VM_DIR}/console.log")
  chmod a+r "${logs[@]}" 2>/dev/null || sudo -n chmod a+r "${logs[@]}" 2>/dev/null || true
}

trap cleanup EXIT SIGINT

# omnictl refuses to talk to a backend with a different API version, so take
# it out of the Omni image under test.

OMNICTL="${TMP}/omnictl"

docker pull -q "${OMNI_IMAGE}"
docker pull -q "${OMNI_INTEGRATION_TEST_IMAGE}"

OMNICTL_CONTAINER=$(docker create "${OMNI_IMAGE}")
docker cp "${OMNICTL_CONTAINER}:/omnictl/omnictl-linux-amd64" "${OMNICTL}" >/dev/null
docker rm -v "${OMNICTL_CONTAINER}" >/dev/null
chmod +x "${OMNICTL}"

# DevStack (Keystone, Glance, Nova, Neutron/OVN, Cinder, Placement) in a VM.

scripts/devstack/vm.sh up --workdir "${DEVSTACK_VM_DIR}"

VM_SSH=(ssh -F "${DEVSTACK_VM_DIR}/ssh_config" devstack-vm)

"${VM_SSH[@]}" "sudo mkdir -p ${DEVSTACK_DIR} && sudo chown stack: ${DEVSTACK_DIR}"
scp -F "${DEVSTACK_VM_DIR}/ssh_config" -q scripts/devstack/install.sh scripts/devstack/local.conf "devstack-vm:${DEVSTACK_DIR}/"

# GITHUB_ACTIONS is forwarded so install.sh keeps emitting ::add-mask:: for
# the generated secrets (its output comes back through this SSH session).
"${VM_SSH[@]}" "GITHUB_ACTIONS=${GITHUB_ACTIONS:-} bash ${DEVSTACK_DIR}/install.sh --cloud-name ${CLOUD_NAME} --workdir ${DEVSTACK_DIR}"

# The clouds file points at http://127.0.0.1/identity, which the VM's port
# forward makes valid on the runner as well.
export OS_CLOUD="${CLOUD_NAME}"
export OS_CLIENT_CONFIG_FILE="${TMP}/${CLOUD_NAME}-clouds.yaml"

(umask 177 && "${VM_SSH[@]}" "cat ~/${CLOUD_NAME}-clouds.yaml" > "${OS_CLIENT_CONFIG_FILE}")

"${PROVIDER_BIN}" check-cloud --cloud "${CLOUD_NAME}"

# Vault holds Omni's etcd encryption key.

docker run --rm -d --cap-add=IPC_LOCK -p 8200:8200 -e 'VAULT_DEV_ROOT_TOKEN_ID=dev-o-token' --name vault-dev hashicorp/vault:1.15 >/dev/null

for _ in $(seq 1 30); do
  docker exec -e VAULT_ADDR='http://0.0.0.0:8200' -e VAULT_TOKEN=dev-o-token vault-dev vault status >/dev/null 2>&1 && break
  sleep 1
done

docker cp hack/certs/key.private vault-dev:/tmp/key.private
docker exec -e VAULT_ADDR='http://0.0.0.0:8200' -e VAULT_TOKEN=dev-o-token vault-dev \
  vault kv put -mount=secret omni-private-key private-key=@/tmp/key.private >/dev/null

# Omni.
#
# Omni requires an authentication provider, but nobody logs in during the
# test, everything goes through the initial service account. The Auth0
# provider only contacts its domain when a user logs in, so placeholder values
# are enough.

mkdir -p _out/omni/

# Omni reads the image factory token from a file, placed in the mounted
# directory that is not uploaded as an artifact.
printf '%s' "${IMAGE_FACTORY_TOKEN}" > _out/omni/factory-token

docker run -d --network host \
  -v "$(pwd)/hack/certs:/certs" \
  -v "$(pwd)/_out/omni:/_out" \
  --cap-add=NET_ADMIN \
  --device=/dev/net/tun \
  -e SIDEROLINK_DEV_JOIN_TOKEN="${JOIN_TOKEN}" \
  -e VAULT_TOKEN=dev-o-token \
  -e VAULT_ADDR='http://127.0.0.1:8200' \
  --name omni \
  "${OMNI_IMAGE}" \
  --siderolink-wireguard-advertised-addr "${OMNI_ADVERTISED_HOST}:${SIDEROLINK_PORT}" \
  --machine-api-advertised-url "grpc://${OMNI_ADVERTISED_HOST}:8090" \
  --machine-api-bind-addr 0.0.0.0:8090 \
  --siderolink-wireguard-bind-addr "0.0.0.0:${SIDEROLINK_PORT}" \
  --event-sink-port 8091 \
  --advertised-api-url "${OMNI_ENDPOINT}/" \
  --auth-auth0-enabled true \
  --auth-auth0-client-id placeholder \
  --auth-auth0-domain auth0.invalid \
  --initial-users test-user@siderolabs.com \
  --private-key-source "vault://secret/omni-private-key" \
  --public-key-files "/certs/key.public" \
  --bind-addr 0.0.0.0:8099 \
  --key /certs/localhost-key.pem \
  --cert /certs/localhost.pem \
  --etcd-embedded-unsafe-fsync=true \
  --create-initial-service-account \
  --sqlite-storage-path db.sql \
  --initial-service-account-key-path=/_out/key \
  --eula-accept-email test-user@siderolabs.com \
  --eula-accept-name "Test User" \
  --primary-factory-url "${IMAGE_FACTORY_URL}" \
  --primary-factory-token-file /_out/factory-token \
  --primary-factory-machine-token-ttl 8h \
  "${REGISTRY_MIRROR_FLAGS[@]}" >/dev/null

# Omni runs from a scratch image and writes the key as root: read it through a
# throwaway container sharing Omni's volume.

function omni_key() {
  docker run --rm --volumes-from omni alpine sh -c '[ -s /_out/key ] && cat /_out/key' 2>/dev/null
}

deadline=$(( $(date +%s) + 300 ))

until [[ -n "$(omni_key)" ]]; do
  if [[ $(date +%s) -gt ${deadline} ]]; then
    echo "Omni did not write the service-account key within deadline" >&2
    docker logs omni 2>&1 | tail -50 >&2 || true
    exit 1
  fi

  sleep 2
done

OMNI_SERVICE_ACCOUNT_KEY="$(omni_key)"
export OMNI_ENDPOINT OMNI_SERVICE_ACCOUNT_KEY

# Register the infra provider and start it with its own service account.

PROVIDER_KEY="$("${OMNICTL}" --insecure-skip-tls-verify infraprovider create openstack | sed -n 's/^OMNI_SERVICE_ACCOUNT_KEY=//p')"

if [[ -z "${PROVIDER_KEY}" ]]; then
  echo "failed to create the infra provider service account" >&2
  exit 1
fi

nice -n 10 "${PROVIDER_BIN}" \
  --omni-api-endpoint "${OMNI_ENDPOINT}" \
  --omni-service-account-key "${PROVIDER_KEY}" \
  --cloud "${CLOUD_NAME}" \
  --insecure-skip-verify > "${TMP}/provider.log" 2>&1 &

(while true; do sleep 60; save_consoles || true; done) &
CONSOLE_WATCHER_PID=$!

# Omni integration test: auto-provision scale up and down.

docker run --rm \
  -v "$(pwd)/hack/certs:/etc/ssl/certs" \
  -e SSL_CERT_DIR=/etc/ssl/certs \
  -e OMNI_SERVICE_ACCOUNT_KEY \
  --network host \
  "${OMNI_INTEGRATION_TEST_IMAGE}" \
  --omni.endpoint "${OMNI_ENDPOINT}" \
  --omni.talos-version="${TALOS_VERSION}" \
  --test.run "TestIntegration/Suites/(ScaleUpAndDownAutoProvisionMachineSets)" \
  --omni.infra-provider=openstack \
  --omni.scale-timeout 20m \
  --omni.provider-data="{${PROVIDER_DATA}}" \
  --test.failfast \
  --omni.kubernetes-version="${K8S_VERSION}" \
  --test.v
