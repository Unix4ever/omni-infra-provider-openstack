# omni-infra-provider-openstack

OpenStack infrastructure provider for [Omni](https://omni.siderolabs.com):
provisions Talos machines as Nova servers, declaratively, driven by Omni
machine classes.

## Highlights

- **Boot from volume with AZ affinity** — all disks (boot + data) ride the
  Nova BDM train: same availability zone as the server, safe with
  `cross_az_attach=False` (the CAPO `from: Machine` lesson).
- **Automatic availability zone rotation** — `availability_zone: auto`
  reads the zones **live from Nova** and spreads machines statelessly
  (round-robin keyed by machine request id).
  No other Omni provider does this.
- **Server groups (anti-affinity)** — spread control planes across hosts.
- **Security groups, metadata, additional disks** — full machine shaping.
- **Per-machine join tokens** — media stays pristine
  (`WithoutConnectionParams`), every machine gets its own token via
  config drive.

## Machine Class Configuration

The `providerdata` of an auto-provision machine class follows this schema:

```yaml
config:
  flavor: SCS-2V-8              # Nova flavor name or ID
  network: my-network            # Neutron network name or ID
  security_groups:               # port security groups (egress to Omni!)
    - default
  disk_size: 20                  # boot volume size in GB
  volume_type: fast-ssd          # optional Cinder type for the boot volume
  availability_zone: auto        # zone name, "auto" (rotate live from Nova), or empty
  server_group: control-plane-spread  # optional Nova server group (spread!)
  architecture: amd64            # Talos image architecture
  firmware: uefi                 # optional: "uefi" or "bios" (empty = Nova default)
  metadata:                      # optional Nova server metadata
    managed-by: omni-infra-provider-openstack
  additional_disks:              # extra data volumes (e.g. Longhorn)
    - size_gb: 100
      volume_type: fast-ssd
  additional_nics:               # extra network interfaces (guild parity!)
    - network: storage-network
      security_groups: [storage]
```

## Anti-Affinity (Server Groups)

Omni does not know physical topology — spreading is infrastructure business:

```bash
    openstack server group create --policy soft-anti-affinity control-plane-spread
    openstack server group create --policy soft-anti-affinity worker-spread
```

## Deployment (self-hosted Omni)

Run the provider as a container next to your Omni instance (Podman/Quadlet):

1. Omni UI → Infrastructure Providers → Create (`openstack`) — copy the
   generated service account key (the birth key, not a user account!).
2. Provide `clouds.yaml` (application credential, least privilege) and the
   key via env file; point `OS_CLOUD` and `OMNI_ENDPOINT` at your realm.
3. Create a machine class (UI form comes from this provider's schema),
   then a cluster — machines are born as Nova servers.

## Commands

```bash
    make omni-infra-provider-openstack             # builds _out/omni-infra-provider-openstack-linux-{amd64,arm64}
    _out/omni-infra-provider-openstack-linux-amd64 check-cloud --cloud <cloud>  # auth, flavors, images probe
    _out/omni-infra-provider-openstack-linux-amd64 smoke-test --cloud <cloud>   # create + fully clean up a test server
        --network S --image S [--flavor S] [--disk-size N]
        [--extra-disks N] [--server-group S]
```

Credentials come from `~/.config/openstack/clouds.yaml` (application
credential); the provider reads them itself — never commit them.

## Testing

Two layers, both wired into CI:

- `make unit-tests` — hermetic Tier-1 API contract tests (gophercloud fake
  transport; no OpenStack needed); `make unit-tests-race` adds the race
  detector.
- `make run-integration-test`: integration test (`hack/test/integration.sh`),
  run the same way as in `omni-infra-provider-proxmox`: Omni's own
  `omni-integration-test` image drives the
  `ScaleUpAndDownAutoProvisionMachineSets` suite through this provider
  (a cluster scaled 1+0, 1+1, 3+1, 3+0 and back to 1+0 with real Talos machines).
  Runs on every PR as the `integration-test` job of
  `.github/workflows/ci.yaml` (configured as the `run-integration-test`
  step in `.kres.yaml`); Omni and provider logs are uploaded as the
  `omni-logs` artifact.

The integration test needs:

- DevStack (stable/2026.2), which runs inside a throwaway Ubuntu VM
  (`scripts/devstack/vm.sh`, QEMU with user-mode networking).
  The host needs QEMU, `/dev/kvm` (nested virtualization for the Talos
  guests) and free ports `127.0.0.1:80`, `9292`, `9696` and `2222`.
- Docker, for Omni, Vault and `omni-integration-test`; Omni listens on
  `8099`, `8090`, `8091`, `20180` (UDP) and Vault on `8200`.
- An enterprise image factory token in
  `IMAGE_FACTORY_ENTERPRISE_STAGING_TOKEN`; CI decrypts it from
  `.secrets.yaml` with SOPS.

Run it as root or as a user with passwordless sudo (for QEMU and, when
missing, the QEMU packages).
The VM serial console is saved to `/tmp/devstack-vm/console.log`.

## OCI Image

Prebuilt multi-arch image (amd64/arm64):
`ghcr.io/siderolabs/omni-infra-provider-openstack:latest` (or any specific version from the Github releases)

## License

MPL-2.0
