#!/usr/bin/env zsh
# rex: Rex terminal CLI on PATH (macOS) + Amber on PATH (any OS) + completions
#
# The `rex` CLI does not live in the /Applications bundle: it ships inside the
# Rex Server bundle under Application Support. Rex puts that directory on PATH
# (and sets REX_BIN_DIR) only for shells IT spawns — so in any other terminal,
# tmux, ssh-in, or a launchd-run script, `rex` is missing. This module makes it
# available everywhere, gated on the app actually being installed. On Linux
# (Rex Rune / the apt `rex` package) rex is already on PATH, so only the Amber
# part applies there.
#
# zstyle (all optional):
#   zstyle ':zdot:rex' app     <path...>   (macOS) app bundles that count as "installed"
#                                          (default: /Applications/Rex.app
#                                           "/Applications/Rex Beta.app")
#   zstyle ':zdot:rex' bin-dir <path>      (macOS) dir containing the `rex` binary
#                                          (default: $REX_BIN_DIR, else the
#                                           RexServer Versions/Current bundle)
#   zstyle ':zdot:rex' amber   <path>      the `amber` binary (Rex plugin manager)
#                                          (default: `amber` on PATH, e.g.
#                                           Homebrew's amber-rex, else
#                                           ~/.local/share/rex/amber/bin/amber)

# macOS: put the bundled `rex` CLI on PATH when a Rex app is installed.
_rex_path_macos() {
    # Installed? Any configured app bundle present.
    local -a apps
    zstyle -a ':zdot:rex' app apps \
        || apps=(/Applications/Rex.app "/Applications/Rex Beta.app")
    local app installed=0
    for app in "${apps[@]}"; do
        [[ -d "$app" ]] && { installed=1; break }
    done
    (( installed )) || return 0

    # Only if rex doesn't already resolve (e.g. inside a Rex-spawned shell,
    # whose PATH carries the versioned bundle dir) — don't add a second copy.
    (( $+commands[rex] )) && return 0
    local bin_dir
    zstyle -s ':zdot:rex' bin-dir bin_dir \
        || bin_dir="${REX_BIN_DIR:-${HOME}/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS}"
    [[ -x "$bin_dir/rex" ]] && (( ! ${path[(Ie)$bin_dir]} )) && path+=("$bin_dir")
}

# Amber (Rex plugin manager), any OS: resolve the binary (zstyle override >
# PATH, which covers Homebrew's amber-rex > the install.sh default), make sure
# `amber` itself resolves, then let `amber init` put the shared plugin bin dir
# on PATH. Amber manages the local Rex server's plugins, so skip it where rex
# isn't installed (e.g. a machine with only the Rex Rune client).
_rex_amber() {
    (( $+commands[rex] )) || return 0
    local amber
    if ! zstyle -s ':zdot:rex' amber amber; then
        if (( $+commands[amber] )); then
            amber=$commands[amber]
        else
            amber=${XDG_DATA_HOME:-$HOME/.local/share}/rex/amber/bin/amber
        fi
    fi
    [[ -x $amber ]] || return 0
    local amber_dir=${amber:a:h}
    (( $+commands[amber] )) || (( ${path[(Ie)$amber_dir]} )) || path+=("$amber_dir")
    eval "$("$amber" init zsh)"
}

_rex_init() {
    # macOS: rex lives inside the app bundle, off PATH outside Rex-spawned
    # shells. Linux: the apt package installs /usr/bin/rex, nothing to do.
    if zdot_is_macos; then
        _rex_path_macos
    fi
    _rex_amber

    # Generated into the zdot completions dir by refresh_completions; each is
    # skipped if its command isn't on PATH, regenerated when the binary is newer.
    zdot_register_completion_file "rex" "rex completion zsh"
    zdot_register_completion_file "amber" "amber completion zsh"
}

# --provides-tool rex: _rex_init is what puts rex on PATH, so consumers using
# --requires-optional-tool rex order after it (and are gate-skipped if absent).
# --group completions-producers: _rex_init registers completions in its body
# (and puts rex on PATH for the gen command), so completions finalization must
# wait for it (see modules/completions).
zdot_simple_hook rex \
    --requires-group rex-configure \
    --provides-tool rex \
    --group completions-producers
