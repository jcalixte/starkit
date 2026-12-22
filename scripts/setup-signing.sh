#!/usr/bin/env bash
# Creates a self-signed code-signing identity in the login keychain.
#
# macOS ties the Accessibility grant to an app's code signature, and an ad-hoc signature changes on
# every build. A stable identity pins the designated requirement, so the grant survives rebuilds.
#
# The certificate is never trusted as a root and need not be: codesign accepts it by name, and TCC
# matches on the leaf certificate hash. It will not appear in
# `security find-identity -v -p codesigning`, which lists only trusted identities.
#
# Run once per machine, before install.sh. Idempotent. Asks for the login keychain password once.
set -euo pipefail

CERT_CN="Starkit Self-Signed"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
OPENSSL=/usr/bin/openssl
# The p12 is transient and deleted below. It needs a non-empty password because
# `security import` fails MAC verification on password-less bundles.
P12_PASSWORD=starkit-transient

# `security import -A` is only half of it: macOS also keeps a partition list per key, and codesign
# is not on it after an import. Without this the first signing attempt shows a SecurityAgent
# prompt, and where that dialog cannot be clicked codesign blocks forever. Setting the partition
# list needs the login keychain's password.
authorise_codesign() {
	if [ ! -t 0 ]; then
		echo "! Not running in a terminal, so codesign cannot be authorised now."
		echo "  Re-run scripts/setup-signing.sh from a terminal, or the first build will hang"
		echo "  on an invisible keychain prompt."
		return 0
	fi

	printf 'Login keychain password (not echoed, not stored): '
	IFS= read -rs keychain_password
	printf '\n'

	if security set-key-partition-list \
		-S apple-tool:,apple:,codesign: \
		-s -k "$keychain_password" "$KEYCHAIN" >/dev/null 2>&1; then
		echo "✓ codesign is authorised to use the key, so the first build shows no prompt."
	else
		echo "! Could not set the partition list; the password may have been wrong."
		echo "  The first build will show a keychain prompt instead. Click Always Allow."
	fi
	unset keychain_password
}

if security find-certificate -c "$CERT_CN" "$KEYCHAIN" >/dev/null 2>&1; then
	echo "✓ Code-signing identity '$CERT_CN' already exists."
	echo "  Re-authorising codesign anyway, in case the partition list was never set."
	authorise_codesign
	exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

cat >"$tmp/openssl.cnf" <<EOF
[ req ]
distinguished_name = dn
x509_extensions    = ext
prompt             = no

[ dn ]
CN = $CERT_CN

[ ext ]
basicConstraints = critical,CA:false
keyUsage         = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF

echo "Generating a self-signed code-signing certificate…"
"$OPENSSL" req -x509 -newkey rsa:2048 -sha256 -days 3650 -nodes \
	-config "$tmp/openssl.cnf" \
	-keyout "$tmp/key.pem" -out "$tmp/cert.pem" 2>/dev/null

"$OPENSSL" pkcs12 -export \
	-inkey "$tmp/key.pem" -in "$tmp/cert.pem" \
	-name "$CERT_CN" -out "$tmp/identity.p12" -passout "pass:$P12_PASSWORD"

echo "Importing it into your login keychain…"
security import "$tmp/identity.p12" -k "$KEYCHAIN" -P "$P12_PASSWORD" -T /usr/bin/codesign -A

authorise_codesign

echo "✓ Identity '$CERT_CN' is ready. Run scripts/install.sh next."
