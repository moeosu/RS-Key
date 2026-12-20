# SPDX-License-Identifier: AGPL-3.0-only
# Copyright (C) 2026 RS-Key contributors
{ pkgs }:
pkgs.picotool.overrideAttrs (old: {
  # Patch the pinned picotool source by exact text, rather than relying on
  # context-free unified-diff line offsets (which failed on Windows).
  patches = old.patches or [ ];
  postPatch = (old.postPatch or "") + ''
    substituteInPlace bintool/mbedtls_wrapper.c \
      --replace-fail 'if (r[i] != 0) {' 'if (r[i] != 0 || (r[i + 1] & 0x80)) {' \
      --replace-fail 'if (s[i] != 0) {' 'if (s[i] != 0 || (s[i + 1] & 0x80)) {' \
      --replace-fail 'memcpy(r + (32 - b2), sig->der + 4, (32 - b2));' 'memcpy(r + (32 - b2), sig->der + 4, b2);' \
      --replace-fail 'memcpy(s + (32 - b3), sig->der + 6 + b2, (32 - b3));' 'memcpy(s + (32 - b3), sig->der + 6 + b2, b3);'

    substituteInPlace bintool/bintool.cpp \
      --replace-fail '        signature_t sig;' '        signature_t sig{};' \
      --replace-fail '        sign_sha256(entropy, sizeof(entropy), &sha256, &public_key, &private_key, &sig);
        dumper("SIG", sig);

        uint32_t err = verify_signature_secp256k1(&sig, &public_key, &sha256);' \
'        sign_sha256(entropy, sizeof(entropy), &sha256, &public_key, &private_key, &sig);
        dumper("SIG", sig);

        // Verify the raw signature that is published, not the cached DER.
        sig.der_len = 0;
        uint32_t err = verify_signature_secp256k1(&sig, &public_key, &sha256);'

    cp \${./picotool-signature-tests.c} rsk-signature-tests.c
    cat >> CMakeLists.txt <<'EOF'
add_executable(rsk-signature-tests rsk-signature-tests.c)
target_link_libraries(rsk-signature-tests PRIVATE bintool)
EOF
  '';
  postBuild = (old.postBuild or "") + ''
    ./rsk-signature-tests
  '';
})