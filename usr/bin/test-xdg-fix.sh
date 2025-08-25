#!/bin/bash
# Quick test for the XDG_CURRENT_DESKTOP fix

set -Eeu -o pipefail

echo "Testing XDG_CURRENT_DESKTOP handling..."

# Unset the variable to simulate startup conditions
unset XDG_CURRENT_DESKTOP 2>/dev/null || true

echo "XDG_CURRENT_DESKTOP is: ${XDG_CURRENT_DESKTOP:-UNSET}"

# Test the problematic line
if [ "${XDG_CURRENT_DESKTOP:-}" = "COSMIC" ]; then
    echo "Would detect COSMIC (this shouldn't happen)"
else
    echo "✓ COSMIC not detected (correct)"
fi

# Test with COSMIC set
export XDG_CURRENT_DESKTOP="COSMIC"
echo "Set XDG_CURRENT_DESKTOP to: $XDG_CURRENT_DESKTOP"

if [ "${XDG_CURRENT_DESKTOP:-}" = "COSMIC" ]; then
    echo "✓ COSMIC detected (correct)"
else
    echo "Would not detect COSMIC (this shouldn't happen)"
fi

echo "Test completed successfully!"
