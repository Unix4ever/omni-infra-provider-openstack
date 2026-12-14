## [omni-infra-provider-openstack 0.2.6](https://github.com/siderolabs/omni-infra-provider-openstack/releases/tag/v0.2.6) (2026-12-14)

Welcome to the v0.2.6 release of omni-infra-provider-openstack!



Please try out the release binaries and report any issues at
https://github.com/siderolabs/omni-infra-provider-openstack/issues.

### Contributors

* Peter Janos Sinka
* Artem Chernyshev

### Changes
<details><summary>59 commits</summary>
<p>

* [`320120f`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/320120f3c5ede3739f19a7eb7ee95b0b3027285b) chore: kresify the repo, fix linter errors
* [`87ba1f4`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/87ba1f44b839d892018b3a516c05e11438ba159d) docs: bump readme to v0.2.5
* [`1338f19`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/1338f19996cf0932f0f21622e6570e0ed333f997) chore: bump e2e omni to v1.14.0
* [`6ab7456`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/6ab7456b093ea706550b7929f70665094b6dda8d) docs: park tls and env-auth on roadmap
* [`935010f`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/935010fc233912cf4271fa6c167271da8787b2a7) fix: raise request name limit to Nova's 255
* [`2c88879`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/2c88879b2f3cb190059e3cc996833d1b9e939721) docs: drop stale v0.1.0 reference in roadmap
* [`7c7723c`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/7c7723c4f76051d20e4a9cd20c02508b627a9cc8) docs: bump readme to v0.2.3
* [`af34ecd`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/af34ecdc8baed82613ba96def581ed01f69aa89e) docs: document binary version stamping
* [`418120d`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/418120dc7343016a042e14854872bc4d8cdadad5) fix: stamp binary version in make build
* [`18e7467`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/18e7467ef80e8fc3c913fcfe6266302ca0b43e61) fix: use full package path in ldflags stamping
* [`08c6484`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/08c64847a759433a6c8dc89cce0f762fcce7a93d) refactor: extract firmwareImage helper
* [`4be1c8c`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/4be1c8c58016a8a9ce8ad09bffab6b58f4ca0f1c) refactor: validate firmware before media resolve
* [`5bc3d3f`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/5bc3d3ffd1491f382168b176608f6d4ce66b109b) feat: wire firmware into image provisioning
* [`5bcdeb8`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/5bcdeb88e522b85ad1505ec20d792daf9142cd2a) feat: pass glance properties through EnsureImage
* [`56ea9af`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/56ea9af92d0330d8d8c50b1ef05f2eec2bd8bb14) feat: add firmware machine class field
* [`21c31b1`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/21c31b1a3ff78070736ab8c3c6d60c3add919fb0) fix: stamp release version into binary via build-arg
* [`91b3102`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/91b3102a5e1d4cafd2513778c4fe359942532fea) docs: update status and image reference for v0.2.0
* [`5d944ac`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/5d944accccf1b53359fe85bba390ad23b71fd1fa) chore: harden ci diagnostics and retries
* [`ddf3e97`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/ddf3e977b849c4d56040334dd6abd1f38fa03e3b) test: harden e2e volume and port asserts
* [`0cb3e31`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/0cb3e317bef4ce02b2222a5e3774ade871bb7c99) fix: join all endpoint fallback errors
* [`cea2a64`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/cea2a64e4572a4e7a1e079d540261c9312ea47a9) fix: retry transient cleanup errors instead of failing hard
* [`838b9b7`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/838b9b7603af34cb89982dc2746cbbc593894848) docs: warn about local e2e purge blast radius
* [`026daa9`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/026daa98074b195c8d806d4562e17d6b699f4288) docs: e2e testing guide and chronicle
* [`3f0d5e8`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/3f0d5e81bc3ed33dc9f410cf073241226e1a9dbf) fix: set compute microversion for e2e flavor check
* [`95c1edf`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/95c1edfdbce0cf5f173ddc59f4ca37e3a0f95610) feat: nightly devstack e2e workflow
* [`9318790`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/9318790b060ace8f4c46edde70acb0beca8832c2) feat: e2e provision-deprovision test with build tag
* [`dce9c27`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/dce9c2721fd0c0caf7693cd9eb48306d10c89641) fix: read port security groups from security_group_ids
* [`57af085`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/57af08509882f3b42d2773b22ce5461a2083c2b1) fix: read managed-by from properties and harden volume/port checks
* [`9f66c54`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/9f66c545c30bb489175947c9f448d601fabcfc0b) fix: rename machineset to omni-e2e-control-planes
* [`3de2f59`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/3de2f5918f891bfe96fc8173526c5718ef5fadbc) fix: add required role-controlplane label to machineset
* [`c79b8c3`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/c79b8c355a559dc52245afa9b5d2fe74291418b8) fix: parse version lists from cosi yaml not json
* [`51175ab`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/51175ab3e67101ab150c4dfe6fc1e84c07e97116) fix: create cluster before machineset apply
* [`884cbff`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/884cbff6907c95f7e3903599e42f432dd2d3f745) fix: drop redundant egress rule in sg step
* [`35e52a0`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/35e52a07371ac54160a2a171f94361c19362d76a) feat: spike machine provisioning phase
* [`777a2f8`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/777a2f867fda574cc0bf99d25f12ba5312b8aaf4) fix: resolve security group names to ids
* [`853dd36`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/853dd36b30b814abd0f1dabef3312d354dfa1973) fix: cinder endpoint type fallback
* [`39df025`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/39df0251b5ce1c98c2c791727650ca7cf78c7371) fix: set auth_type in generated clouds file
* [`8e9cd68`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/8e9cd6818a16c3995a7f55805076f6c709786dbd) fix: surface app-cred verify diagnostics
* [`ee969f5`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/ee969f585d3131efcb15e27e0d93da352f51069c) fix: parse Title Case app-cred json keys
* [`84a8a20`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/84a8a20513da4a5f22ebc1d1b2c454958e19ab37) fix: instrument app-cred step
* [`05d8c40`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/05d8c40bcb5b97a5874b2c0cd95e27f751bbff58) fix: neutralize preinstalled mysql before devstack
* [`c94beba`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/c94bebaed170e2a8d72b4756cebb131fca9d0f12) fix: strip postgres server-dev from devstack packages
* [`b6e87b9`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/b6e87b993305a40e655ce6a29f5eb95850058e45) fix: purge firefox before dist-upgrade
* [`5a41317`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/5a4131766acfc418e14a240150ea1db1d68d3b05) fix: upgrade runner packages before devstack install
* [`8185a36`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/8185a3656167f99f2fa42ccc9a2d3f3293d2c04f) fix: write devstack passwords as concrete values
* [`cb4d44d`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/cb4d44d70335eeaa55f8cdd27691b07aa172c9a5) fix: define admin password before references in local.conf
* [`f4db7cd`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/f4db7cd6f176875a645763f02c748edb2912bcbd) feat: devstack bootstrap for spike workflow
* [`331a957`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/331a957e2eadd40bb810d4e865b0024e5093028d) fix: use admin SA for infraprovider list step
* [`46116c8`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/46116c8ae9dad672f4c4763a596658fbf730f961) feat: spike workflow for omni bootstrap and provider registration
* [`6c9fef1`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/6c9fef1aa9c2df901d01ffaad6d2d30cb0f014a0) chore: ignore local agent session dirs
* [`b47a70b`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/b47a70b4f23e04eee4e886a9d7ae09d487112529) ci: run vet and tests on push and pr
* [`46627d1`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/46627d1af5bb34dfe172cd2132ace373cf2975f3) test: cover delete server cleanup flows
* [`d29cac0`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/d29cac07f2aeea4feb212847eb66abae0610ecff) test: cover glance image ensure flows
* [`53f9395`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/53f939543b70bf9f7f470738c00911267761d896) test: cover create server failure cleanup
* [`0a9be65`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/0a9be65d0ff7f265513de266f0dd48a9f1c98793) test: pin create server request wire contract
* [`6f2af42`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/6f2af42f6986dbf8aa3c4c986d69e488c3d3744b) test: cover status zones and image lookups
* [`1068c11`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/1068c1145ff384af66a5df8c7235c2cfb32b2c77) test: add openstack harness and resolvers
* [`7afa39b`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/7afa39bf5f5e45938bb333b77a54a31995bd99cf) docs: update readme for v0.1.0 release
* [`29e5d3d`](https://github.com/siderolabs/omni-infra-provider-openstack/commit/29e5d3da6abb7f98ef57489980484bbf3d7a7974) feat: initial public release
</p>
</details>

### Dependency Changes

This release has no dependency changes

