#!/bin/sh
# Build phase: stop Release builds that still carry the placeholder app key.
# Debug builds only warn, so the project builds out of the box.
if [ -z "$BRAND_APP_KEY" ] || echo "$BRAND_APP_KEY" | grep -q "REPLACE_ME"; then
  MSG="BRAND_APP_KEY is still the placeholder. Put your brand's app key (VPNBuilder portal > Developers) in Config/Local.xcconfig or Config/Brand.xcconfig."
  if [ "$CONFIGURATION" = "Release" ]; then
    echo "error: $MSG"
    exit 1
  fi
  echo "warning: $MSG"
fi
exit 0
