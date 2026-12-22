#!/usr/bin/env bash
# Installs a single-node virtax on this host and runs one machine. Use a disposable VM.
set -euo pipefail
releases=https://storage.googleapis.com/virtax-releases

echo "::group::host"
uname -r; nproc; free -h; df -h /
ls -l /dev/kvm
grep -E '^CONFIG_(MAPPING_DIRTY_HELPERS|CC_VERSION_TEXT)=' "/boot/config-$(uname -r)" || true
echo "::endgroup::"

read -r card addr < <(ip -4 route get 1.1.1.1 | awk '{for(i=1;i<NF;i++){if($i=="dev")d=$(i+1);if($i=="src")s=$(i+1)}} END{print d,s}')
echo "card=$card addr=$addr"

echo "::group::ssh to this host"
mkdir -p ~/.ssh && chmod 700 ~/.ssh
[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -q -t ed25519 -N '' -f ~/.ssh/id_ed25519
cat ~/.ssh/id_ed25519.pub >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
chmod go-w ~
sudo systemctl start ssh
ssh-keyscan -H "$addr" >> ~/.ssh/known_hosts 2>/dev/null
ssh -o BatchMode=yes "$USER@$addr" 'sudo -n true'
echo "::endgroup::"

sudo sysctl -w net.ipv4.conf.all.rp_filter=2
sudo iptables -I FORWARD -s 10.64.0.0/10 -j ACCEPT
sudo iptables -I FORWARD -d 10.64.0.0/10 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT

echo "::group::install"
curl -fsSLO "$releases/latest/virtax-install-linux-x86_64"
curl -fsSLO "$releases/latest/SHA256SUMS"
grep ' virtax-install-linux-x86_64$' SHA256SUMS | sha256sum -c
chmod +x virtax-install-linux-x86_64
./virtax-install-linux-x86_64 init --example single-node
sed -i -e "s/ubuntu@192\.0\.2\.10/$USER@$addr/" -e "s/192\.0\.2\.10/$addr/g" -e "s/^outside = .*/outside = \"$card\"/" cluster.toml
./virtax-install-linux-x86_64 up cluster.toml
echo "::endgroup::"

curl -fsSL "$releases/install-vx.sh" | sh
export PATH="$HOME/.local/bin:$PATH"
key=$(cat .virtax-state/api-key)
echo "::add-mask::$key"
export VIRTAX_API=$addr VIRTAX_API_KEY=$key
vx node list

boot=$(vx disk from-image docker.io/library/busybox:1.37 --name boot --json | jq -r .id)
vx disk wait "$boot"
machine=$(vx machine create "$boot" --name one --json -- sleep 86400 | jq -r .id)
timeout 120 vx machine wait "$machine" running
[ "$(vx machine exec "$machine" -- hostname)" = one ]
vx machine exec "$machine" -- uname -a
echo "PASS: virtax runs a machine on this host"
