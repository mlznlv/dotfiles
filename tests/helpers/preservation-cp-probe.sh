#!/usr/bin/env bash

# Stands in for cp and damages only the second copy below the replaced
# directory: a failure without output, or wrong bytes with a success status.
set -u

destination=${!#}
case "$destination" in
    */dotfiles/replaced/*)
        printf 'copy\n' >> "$DOTFILES_CP_LOG"
        if [ "$(grep -c copy "$DOTFILES_CP_LOG")" -eq 2 ]; then
            [ "$DOTFILES_CP_MODE" = wrong-bytes ] || exit 1
            printf 'wrong bytes\n' > "$destination"
            exit 0
        fi
        ;;
esac
exec /bin/cp "$@"
