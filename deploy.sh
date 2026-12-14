#!/usr/bin/env bash
# Deploys the Postapad relay to Cloudflare Workers (free plan).
#
# It downloads the pinned bundle from the relay release, checks its SHA-256 against the digest pinned in
# checksums.txt (committed in this kit, not taken from the release), and only then runs wrangler from
# inside the bundle.
#
#   ./deploy.sh                    deploy (or update) the relay
#   ./deploy.sh wrangler <args>    run any wrangler command for the relay, e.g. secret put, tail
set -euo pipefail

RELAY_VERSION="${POSTAPAD_RELAY_VERSION:-0.1.0}"
WRANGLER_VERSION="4.167.0"
RELEASE_REPO="postapad/postapad"

here="$(cd "$(dirname "$0")" && pwd)"
bundle="postapad-relay-cf-${RELAY_VERSION}"
work="${here}/.work"
base="https://github.com/${RELEASE_REPO}/releases/download/relay-v${RELAY_VERSION}"

die() { echo "error: $*" >&2; exit 1; }

command -v node >/dev/null 2>&1 || die "Node.js is needed (install the LTS version from https://nodejs.org)."
command -v npx >/dev/null 2>&1 || die "npx is needed (it comes with Node.js)."
command -v curl >/dev/null 2>&1 || die "curl is needed."
command -v tar >/dev/null 2>&1 || die "tar is needed."

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

command_name="${1:-deploy}"
case "$command_name" in
  deploy) ;;
  wrangler) shift ;;
  *) die "usage: ./deploy.sh [deploy | wrangler <args>]" ;;
esac

rm -rf "$work"
mkdir -p "$work"

echo "Downloading relay ${RELAY_VERSION} from the release..."
curl -fsSL -o "$work/$bundle.tar.gz" "$base/$bundle.tar.gz" \
  || die "download failed: $base/$bundle.tar.gz (is relay-v${RELAY_VERSION} published?)"

sums="$here/checksums.txt"
[ -f "$sums" ] || die "checksums.txt is missing next to this script. Nothing was deployed."
expected="$(tr -d '\r' < "$sums" | awk -v f="$bundle.tar.gz" '{ name = $2; sub(/^\*/, "", name); if (name == f) print $1 }')"
[ -n "$expected" ] || die "checksums.txt has no pinned digest for $bundle.tar.gz (relay ${RELAY_VERSION}). Get a newer copy of this kit. Nothing was deployed."
actual="$(sha256_of "$work/$bundle.tar.gz")"
if [ "$actual" != "$expected" ]; then
  die "checksum mismatch for $bundle.tar.gz. The download is not the bundle this kit pins. Nothing was deployed."
fi
echo "Checksum OK."

tar -xzf "$work/$bundle.tar.gz" -C "$work"
relay_dir="$work/$bundle/relay-cf"
[ -f "$relay_dir/wrangler.toml.template" ] || die "the bundle has no relay-cf/wrangler.toml.template."

# Your settings live in wrangler.toml next to this script; the first run creates it from the template.
config="$here/wrangler.toml"
if [ ! -f "$config" ]; then
  cp "$relay_dir/wrangler.toml.template" "$config"
  echo "Created wrangler.toml from the template. Edit it for your own settings; later runs keep your copy."
fi
cp "$config" "$relay_dir/wrangler.toml"

cd "$relay_dir"

if [ "$command_name" = "wrangler" ]; then
  exec npx --yes "wrangler@${WRANGLER_VERSION}" "$@"
fi

log="$work/deploy.log"
if ! npx --yes "wrangler@${WRANGLER_VERSION}" deploy 2>&1 | tee "$log"; then
  die "wrangler deploy failed. If the message says you are not logged in, run 'npx wrangler login', then ./deploy.sh again."
fi

url="$(grep -o 'https://[A-Za-z0-9.-]*\.workers\.dev' "$log" | head -n 1 || true)"
echo
echo "Relay ${RELAY_VERSION} is deployed."
if [ -n "$url" ]; then
  echo "Paste this address into Postapad (Settings > Sharing > Relays > Add):"
  echo "  ${url/https:/wss:}/"
else
  echo "Paste the wss:// address of your route into Postapad (Settings > Sharing > Relays > Add)."
fi
echo "If you set your own route in wrangler.toml, use that address instead."
