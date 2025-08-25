#!/bin/bash
# This script contains common functions for Regolith session management
# Enhanced with COSMIC session support

# Load configuration
SCRIPT_DIR="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
REGOLITH_CONFIG="$SCRIPT_DIR/regolith-session.conf"
[ -f "$REGOLITH_CONFIG" ] && source "$REGOLITH_CONFIG"

# File Locations - Optional User Overrides
USER_XRESOURCE_OVERRIDE_FILE="$HOME/.config/regolith3/Xresources"
USER_XRESOURCE_SEARCH_PATH="$HOME/.config/regolith3/Xresources.d"

# File Locations - System Defaults
DEFAULT_XRESOURCE_LOOK_PATH="/usr/share/regolith-look/default"

DEFAULT_SYS_I3_CONFIG_FILE="/etc/regolith/i3/config"
DEFAULT_USER_I3_CONFIG_FILE="$HOME/.config/regolith3/i3/config"

DEFAULT_SYS_SWAY_CONFIG_FILE="/etc/regolith/sway/config"
DEFAULT_USER_SWAY_CONFIG_FILE="$HOME/.config/regolith3/sway/config"

# File Locations - Baseline
BASELINE_XRESOURCE_FILE="$HOME/.Xresources"

# Regolith Look directories
DEFAULT_LOOK_ROOT="/usr/share/regolith-look"
USER_LOOK_ROOT="$HOME/.config/regolith3/looks"

# File location - user scripts
USER_POST_LOGOUT_SCRIPT_FILE="$HOME/.config/regolith3/logout"

DEFAULT_SESSION_TYPE="i3"

# COSMIC session configuration
COSMIC_SESSION_PATH="/usr/bin/cosmic-session"
COSMIC_COMPOSITOR="cosmic-comp"
COSMIC_SWAY_CONFIG="/etc/regolith/sway/config"

# Session manager preferences
SESSION_MANAGER="${REGOLITH_SESSION_MANAGER:-auto}"  # auto, gnome, cosmic, minimal
DEBUG_SESSION="${DEBUG_SESSION:-false}"
FALLBACK_BEHAVIOR="${FALLBACK_BEHAVIOR:-gnome}"

# Set the default resource getter
RESOURCE_GETTER="xrescat"
if [ "${XDG_SESSION_TYPE:-}" == "wayland" ]; then
	RESOURCE_GETTER="trawlcat"
fi

# Debug logging function
debug_log() {
    echo "[DEBUG] $*" >&2
}

# Error logging function  
error_log() {
    echo "[ERROR] $*" >&2
}

# Universal session registration function
register_with_session_manager() {
    local session_name="$1"
    local session_type="${2:-unknown}"
    
    debug_log "register_with_session_manager called: name=$session_name, type=$session_type"
    debug_log "NOTIFY_SOCKET: ${NOTIFY_SOCKET:-unset}"
    
    if [ -z "${NOTIFY_SOCKET-}" ]; then
        debug_log "SystemD user session not detected - manual registration required"
        
        # Detection priority: COSMIC -> GNOME -> None
        debug_log "Starting session manager detection..."
        if detect_cosmic_session; then
            debug_log "COSMIC session detected"
            register_with_cosmic "$session_name" "$session_type"
        elif detect_gnome_session_manager; then
            debug_log "GNOME session manager detected"
            register_with_gnome "$session_name" "$session_type" 
        else
            debug_log "No session manager detected"
            register_minimal "$session_name" "$session_type"
        fi
    else
        debug_log "SystemD user session active - registration handled automatically"
    fi
}

# Detect COSMIC session
detect_cosmic_session() {
    debug_log "Checking for COSMIC session..."
    debug_log "XDG_CURRENT_DESKTOP: ${XDG_CURRENT_DESKTOP:-unset}"
    debug_log "COSMIC_SESSION: ${COSMIC_SESSION:-unset}"
    
    # Check multiple indicators of COSMIC session
    if [ "${XDG_CURRENT_DESKTOP:-}" = "COSMIC" ]; then
        debug_log "COSMIC detected via XDG_CURRENT_DESKTOP"
        return 0
    elif pgrep -f "cosmic-session" >/dev/null 2>&1; then
        debug_log "COSMIC detected via running process"
        return 0
    elif [ -n "${COSMIC_SESSION:-}" ]; then
        debug_log "COSMIC detected via COSMIC_SESSION variable"
        return 0
    elif dbus-send --session --dest=com.system76.CosmicSession \
              --print-reply --type=method_call \
              /com/system76/CosmicSession \
              org.freedesktop.DBus.Introspectable.Introspect >/dev/null 2>&1; then
        debug_log "COSMIC detected via D-Bus service"
        return 0
    else
        debug_log "COSMIC not detected"
        return 1
    fi
}

# Detect GNOME session manager
detect_gnome_session_manager() {
    debug_log "Checking for GNOME session manager..."
    if dbus-send --session --dest=org.gnome.SessionManager \
              --print-reply --type=method_call \
              /org/gnome/SessionManager \
              org.freedesktop.DBus.Introspectable.Introspect >/dev/null 2>&1; then
        debug_log "GNOME session manager detected via D-Bus"
        return 0
    else
        debug_log "GNOME session manager not detected"
        return 1
    fi
}

# Register with COSMIC session
register_with_cosmic() {
    local session_name="$1" 
    local session_type="$2"
    
    debug_log "COSMIC session detected - using COSMIC session management"
    
    # COSMIC doesn't require explicit client registration
    # Set environment variables for COSMIC integration
    export REGOLITH_SESSION_NAME="$session_name"
    export REGOLITH_SESSION_TYPE="$session_type"
    
    echo "Registered with COSMIC session manager: $session_name"
}

# Register with GNOME session manager
register_with_gnome() {
    local session_name="$1"
    local session_type="$2"
    
    if [ -n "${DESKTOP_AUTOSTART_ID-}" ]; then
        debug_log "Registering with GNOME session manager: $session_name"
        
        if dbus-send --print-reply --session \
                     --dest=org.gnome.SessionManager \
                     "/org/gnome/SessionManager" \
                     org.gnome.SessionManager.RegisterClient \
                     "string:$session_name" "string:$DESKTOP_AUTOSTART_ID"; then
            echo "Successfully registered with GNOME session manager: $session_name"
        else
            echo "Warning: Failed to register with GNOME session manager" >&2
        fi
    else
        debug_log "DESKTOP_AUTOSTART_ID not set - skipping GNOME registration"
    fi
}

# Minimal session registration
register_minimal() {
    local session_name="$1"
    local session_type="$2"
    
    debug_log "No session manager detected - using minimal registration"
    
    # Create minimal session tracking
    export REGOLITH_SESSION_NAME="$session_name"
    export REGOLITH_SESSION_TYPE="$session_type"
    export REGOLITH_SESSION_PID="$$"
    
    echo "Minimal session registration: $session_name (PID: $$)"
}

# Session manager detection and selection
choose_session_manager() {
    debug_log "choose_session_manager called with SESSION_MANAGER: ${SESSION_MANAGER:-unset}"
    
    case "$SESSION_MANAGER" in
        "auto")
            debug_log "Auto-detecting session manager..."
            
            # Check for COSMIC first (if available and preferred)
            if [ -x "${COSMIC_SESSION_PATH:-}" ]; then
                debug_log "Found COSMIC session manager at: $COSMIC_SESSION_PATH"
                echo "cosmic"
            elif command -v gnome-session >/dev/null 2>&1; then
                debug_log "Found GNOME session manager: $(command -v gnome-session)"
                echo "gnome"
            else
                debug_log "No session manager found, using minimal"
                echo "minimal"
            fi
            ;;
        "cosmic")
            if [ -x "${COSMIC_SESSION_PATH:-}" ]; then
                debug_log "COSMIC session manager requested and found"
                echo "cosmic"
            else
                error_log "COSMIC session manager not found at ${COSMIC_SESSION_PATH:-/usr/bin/cosmic-session}"
                debug_log "Falling back to: $FALLBACK_BEHAVIOR"
                echo "$FALLBACK_BEHAVIOR"
            fi
            ;;
        "gnome")
            if command -v gnome-session >/dev/null 2>&1; then
                debug_log "GNOME session manager requested and found"
                echo "gnome"
            else
                error_log "GNOME session manager not found"
                debug_log "Falling back to minimal"
                echo "minimal"
            fi
            ;;
        *)
            debug_log "Unknown or minimal session manager requested"
            echo "minimal"
            ;;
    esac
}

# Determine where the default i3 and sway config files are
# Sets I3_CONFIG_FILE and SWAY_CONFIG_FILE
resolve_default_config_file() {
    debug_log "resolve_default_config_file called"
    debug_log "DEFAULT_USER_I3_CONFIG_FILE: $DEFAULT_USER_I3_CONFIG_FILE"
    debug_log "DEFAULT_SYS_I3_CONFIG_FILE: $DEFAULT_SYS_I3_CONFIG_FILE"
    debug_log "DEFAULT_USER_SWAY_CONFIG_FILE: $DEFAULT_USER_SWAY_CONFIG_FILE"
    debug_log "DEFAULT_SYS_SWAY_CONFIG_FILE: $DEFAULT_SYS_SWAY_CONFIG_FILE"
    
    if [ -e "$DEFAULT_USER_I3_CONFIG_FILE" ]; then
        I3_CONFIG_FILE="$DEFAULT_USER_I3_CONFIG_FILE"
        debug_log "Using user i3 config: $I3_CONFIG_FILE"
    else
        I3_CONFIG_FILE="$DEFAULT_SYS_I3_CONFIG_FILE"
        debug_log "Using system i3 config: $I3_CONFIG_FILE"
    fi
    
    # To be changed with sway config locations
    if [ -f "$DEFAULT_USER_SWAY_CONFIG_FILE" ]; then
        SWAY_CONFIG_FILE="$DEFAULT_USER_SWAY_CONFIG_FILE"
        debug_log "Using user sway config: $SWAY_CONFIG_FILE"
    else
        SWAY_CONFIG_FILE="$DEFAULT_SYS_SWAY_CONFIG_FILE"
        debug_log "Using system sway config: $SWAY_CONFIG_FILE"
    fi
    
    debug_log "Final I3_CONFIG_FILE: $I3_CONFIG_FILE"
    debug_log "Final SWAY_CONFIG_FILE: $SWAY_CONFIG_FILE"
}

# Load default Xresources
load_standard_xres() {
    if [ -e "$BASELINE_XRESOURCE_FILE" ]; then
        xrdb -merge "$BASELINE_XRESOURCE_FILE"
    fi
}

# Load default Xresources
load_standard_trawlres() {
    if [ -f "$BASELINE_XRESOURCE_FILE" ]; then
        trawldb --merge "$BASELINE_XRESOURCE_FILE"
    fi
}

# Change the quotes in workspace names from double to to single.
# Due to a limitation of the preprocessor they have double quotes.
# The i3-wm workspace command fails with double quotes in the name
# NOTE: Calling this function in Regolith 2 desktop session was removed due to silent failures
xres_i3_cleanup() {
    xrdb -query |grep wm.workspace.|sed "s/\"/'/g"|xrdb -merge
}

trawl_sway_cleanup() {
    trawldb --query wm.workspace.|sed "s/\"/'/g" > $XDG_RUNTIME_DIR/trawl_sway_cleanup.tmp
    trawldb --merge $XDG_RUNTIME_DIR/trawl_sway_cleanup.tmp
}

# 1. Load the Regolith Xresource override file if exists
# 2. Load Regolith Look Xresource as defined in override or use default
# 3. Re-merge Regolith Xresource override file if exists
load_regolith_xres() {
    if [ -e "$USER_XRESOURCE_OVERRIDE_FILE" ]; then
        xrdb -I"$USER_XRESOURCE_SEARCH_PATH" -merge "$USER_XRESOURCE_OVERRIDE_FILE"
    fi

    MOST_RECENT_LOOK=$(ls -td /usr/share/regolith-look/* | head -n 1)

    if [ -d "$MOST_RECENT_LOOK" ]; then
        DEFAULT_XRESOURCE_LOOK_PATH="$MOST_RECENT_LOOK"
    fi

    LOOK_STYLE_ROOT_PATH=$(xrescat regolith.look.path "$DEFAULT_XRESOURCE_LOOK_PATH")

    if [ -d "$LOOK_STYLE_ROOT_PATH" ]; then
        LOOK_STYLE_ROOT_FILE="$LOOK_STYLE_ROOT_PATH/root"
    else 
        LOOK_STYLE_ROOT_FILE="$DEFAULT_XRESOURCE_LOOK_PATH/root"
    fi

    if [ -e "$LOOK_STYLE_ROOT_FILE" ]; then
        xrdb -I"$USER_XRESOURCE_SEARCH_PATH" -merge "$LOOK_STYLE_ROOT_FILE"
    fi #TODO: emit some dialog notifying user of invalid configuration on else

    if [ -e "$USER_XRESOURCE_OVERRIDE_FILE" ]; then
        xrdb -I"$USER_XRESOURCE_SEARCH_PATH" -merge "$USER_XRESOURCE_OVERRIDE_FILE"
    fi
}

# Loads the Xresource files into trawl. 
# NOTE: Will load sway specific reource files
load_regolith_trawlres() {
    if [ -f "$USER_XRESOURCE_OVERRIDE_FILE" ]; then
        trawldb -I "$USER_XRESOURCE_SEARCH_PATH" --merge "$USER_XRESOURCE_OVERRIDE_FILE"
    fi

    MOST_RECENT_LOOK=$(ls -td /usr/share/regolith-look/* | head -n 1)

    if [ -d "$MOST_RECENT_LOOK" ]; then
        DEFAULT_XRESOURCE_LOOK_PATH="$MOST_RECENT_LOOK"
    fi

    LOOK_STYLE_ROOT_PATH=$(trawlcat regolith.look.path "$DEFAULT_XRESOURCE_LOOK_PATH")

    if [ -d "$LOOK_STYLE_ROOT_PATH" ]; then
        LOOK_STYLE_ROOT_FILE="$LOOK_STYLE_ROOT_PATH/root"
    else 
        LOOK_STYLE_ROOT_FILE="$DEFAULT_XRESOURCE_LOOK_PATH/root"
    fi

    if [ -f "$LOOK_STYLE_ROOT_FILE" ]; then
        trawldb -I "$USER_XRESOURCE_SEARCH_PATH" --merge "$LOOK_STYLE_ROOT_FILE" 
    fi #TODO: emit some dialog notifying user of invalid configuration on else
    
    if [ -f "$USER_XRESOURCE_OVERRIDE_FILE" ]; then
        trawldb -I "$USER_XRESOURCE_SEARCH_PATH" --merge "$USER_XRESOURCE_OVERRIDE_FILE"
    fi
}
