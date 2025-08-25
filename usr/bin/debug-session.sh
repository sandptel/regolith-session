#!/bin/bash
# Test script to debug regolith session startup
# This script will run the session with comprehensive debugging

set -Eeu -o pipefail

echo "===== REGOLITH SESSION DEBUG TEST ====="
echo "Testing session startup with debug output..."
echo "Timestamp: $(date)"
echo "User: ${USER:-unknown}"
echo "Shell: $0"
echo ""

# Set debug mode
export DEBUG_SESSION=true

# Test environment
echo "=== Environment Check ==="
echo "XDG_CURRENT_DESKTOP: ${XDG_CURRENT_DESKTOP:-UNSET}"
echo "XDG_SESSION_TYPE: ${XDG_SESSION_TYPE:-UNSET}"
echo "DESKTOP_AUTOSTART_ID: ${DESKTOP_AUTOSTART_ID:-UNSET}"
echo "NOTIFY_SOCKET: ${NOTIFY_SOCKET:-UNSET}"
echo "COSMIC_SESSION: ${COSMIC_SESSION:-UNSET}"
echo ""

# Check if we're in the right directory
SCRIPT_DIR="$(dirname "$(readlink -f "$0")")"
echo "Script directory: $SCRIPT_DIR"
echo ""

# Check for required files
echo "=== File Check ==="
files_to_check=(
    "regolith-session"
    "regolith-session-wayland"
    "regolith-session-x11"
    "regolith-session-common.sh"
    "regolith-session.conf"
)

for file in "${files_to_check[@]}"; do
    full_path="$SCRIPT_DIR/$file"
    if [ -f "$full_path" ]; then
        if [ -x "$full_path" ]; then
            echo "✓ $file (executable)"
        else
            echo "⚠ $file (not executable)"
        fi
    else
        echo "✗ $file (missing)"
    fi
done
echo ""

# Check for required commands
echo "=== Command Check ==="
commands_to_check=(
    "sway"
    "trawld"
    "trawldb" 
    "trawlcat"
    "xrescat"
    "dbus-send"
    "gnome-session"
    "cosmic-session"
)

for cmd in "${commands_to_check[@]}"; do
    if command -v "$cmd" >/dev/null 2>&1; then
        echo "✓ $cmd: $(command -v "$cmd")"
    else
        echo "✗ $cmd: not found"
    fi
done
echo ""

# Test the common functions
echo "=== Common Functions Test ==="
if [ -f "$SCRIPT_DIR/regolith-session-common.sh" ]; then
    echo "Sourcing common functions..."
    source "$SCRIPT_DIR/regolith-session-common.sh"
    echo "✓ Common functions loaded"
    
    echo "Testing choose_session_manager()..."
    chosen_manager=$(choose_session_manager)
    echo "Result: $chosen_manager"
    
    echo "Testing resolve_default_config_file()..."
    resolve_default_config_file
    echo "SWAY_CONFIG_FILE: ${SWAY_CONFIG_FILE:-UNSET}"
    echo "I3_CONFIG_FILE: ${I3_CONFIG_FILE:-UNSET}"
else
    echo "✗ Common functions file not found"
fi
echo ""

# Ask user what to test
echo "=== Test Options ==="
echo "1. Test regolith-session-wayland directly"
echo "2. Test regolith-session with wayland argument"
echo "3. Test with COSMIC session manager forced"
echo "4. Test with GNOME session manager forced"
echo "5. Test with minimal session manager forced"
echo ""

read -p "Choose test (1-5) or Enter to skip: " choice

case "$choice" in
    1)
        echo "Testing regolith-session-wayland directly..."
        exec "$SCRIPT_DIR/regolith-session-wayland"
        ;;
    2)
        echo "Testing regolith-session regolith-wayland..."
        exec "$SCRIPT_DIR/regolith-session" regolith-wayland
        ;;
    3)
        echo "Testing with COSMIC forced..."
        export REGOLITH_SESSION_MANAGER=cosmic
        exec "$SCRIPT_DIR/regolith-session" regolith-wayland
        ;;
    4)
        echo "Testing with GNOME forced..."
        export REGOLITH_SESSION_MANAGER=gnome
        exec "$SCRIPT_DIR/regolith-session" regolith-wayland
        ;;
    5)
        echo "Testing with minimal forced..."
        export REGOLITH_SESSION_MANAGER=minimal
        exec "$SCRIPT_DIR/regolith-session" regolith-wayland
        ;;
    *)
        echo "No test selected. Debug information collected above."
        ;;
esac
