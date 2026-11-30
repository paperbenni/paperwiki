# Show available development commands.
default:
    @just --list

# Install this checkout into lazy.nvim's paperwiki directory.
install:
    #!/usr/bin/env bash
    set -euo pipefail
    lazy_dir="${PAPERWIKI_LAZY_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/${NVIM_APPNAME:-nvim}/lazy/paperwiki}"
    if [ ! -d "$lazy_dir" ]; then
        echo "paperwiki is not installed at: $lazy_dir" >&2
        echo "Install paperbenni/paperwiki with lazy.nvim first, or set PAPERWIKI_LAZY_DIR." >&2
        exit 1
    fi
    rsync -a --delete lua/ "$lazy_dir/lua/"
    mkdir -p "$lazy_dir/doc"
    rsync -a --delete doc/ "$lazy_dir/doc/"
    nvim --headless -u NONE \
        --cmd "set rtp^=$lazy_dir" \
        -c "helptags $lazy_dir/doc" \
        -c "qa!"
    echo "Installed development checkout to $lazy_dir"
    echo "Note: ':Lazy update paperwiki' will overwrite these local changes."

# Run all plugin tests headlessly.
test:
    #!/usr/bin/env bash
    set -euo pipefail
    fzf_dir="${FZF_LUA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/${NVIM_APPNAME:-nvim}/lazy/fzf-lua}"
    for test_file in tests/*.lua; do
        TZ="${TZ:-Europe/Berlin}" FZF_LUA_DIR="$fzf_dir" nvim --headless -u NONE -l "$test_file"
    done

# Run the synthetic performance benchmark.
bench:
    nvim --headless -u NONE -l bench/bench.lua

# Format Lua, tests, and benchmarks.
fmt:
    stylua lua tests bench

# Check formatting without modifying files.
check:
    stylua --check lua tests bench

# Serve the documentation site locally.
docs:
    bun run docs:dev

# Build the documentation site.
docs-build:
    bun run docs:build
