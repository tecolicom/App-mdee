#!/bin/sh
#
# Install mdee @VERSION@, which runs in a container of docker:
#
#   docker run --rm tecolicom/mdee:@VERSION@ | sh
#   docker run --rm tecolicom/mdee:@VERSION@ | sh -s DIRECTORY
#
# It puts a single file, mdee, in DIRECTORY, or in ~/.local/bin or ~/bin,
# whichever is in PATH.  To uninstall it, remove the file.
#
die() { echo "mdee: $*" >&2; exit 1; }

main() {
    image=tecolicom/mdee:@VERSION@
    bash -c '((BASH_VERSINFO[0] * 100 + BASH_VERSINFO[1] >= 404))' 2>/dev/null ||
        die "bash 4.4 or later is required in PATH"
    dir=${1:-}
    if [ -z "$dir" ]; then
        for d in "$HOME/.local/bin" "$HOME/bin"; do
            case :$PATH: in *":$d:"*) [ -d "$d" ] && dir=$d && break ;; esac
        done
    fi
    [ -n "$dir" ] || die "neither ~/.local/bin nor ~/bin is a directory in PATH; give one: | sh -s DIRECTORY"
    [ -d "$dir" ] || die "$dir: no such directory"
    file=$dir/mdee
    if [ -e "$file" ] || [ -L "$file" ]; then
        grep -q '^# getoptlong.sh embedded by mdee --bundle$' "$file" 2>/dev/null ||
            die "$file: another mdee is there; it is left as it is"
    fi
    new=$(mktemp "$dir/.mdee.XXXXXX") || die "cannot write in $dir"
    trap 'rm -f "$new"' EXIT
    docker run --rm "$image" mdee --bundle > "$new" </dev/null && [ -s "$new" ] ||
        die "cannot get mdee from $image"
    chmod 755 "$new" && mv -f "$new" "$file" || die "cannot write $file"
    echo "$file: installed; try: mdee FILE.md"
    found=$(command -v mdee) || found=
    [ "$found" = "$file" ] ||
        echo "note: mdee in PATH is ${found:-not found}, not this one"
}
main "$@"
