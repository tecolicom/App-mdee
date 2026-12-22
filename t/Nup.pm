package t::Nup;

# mdee asks nup the size of the panes by --geometry each time it runs,
# and that takes most of the time of a dry-run.  In a test which uses
# this module, the answer of nup to the same question is taken again
# from a file: the first one is always that of the real nup.

use v5.14;
use warnings;
use File::Temp qw(tempdir);

my $dir = tempdir(CLEANUP => 1);
chomp(my $nup = `command -v nup 2>/dev/null` // '');

if ($nup) {
    open my $fh, '>', "$dir/nup" or die "$dir/nup: $!\n";
    print $fh <<"END";
#!/bin/sh
nup='$nup' dir='$dir'
END
    print $fh <<'END';
case " $* " in
    *" --geometry "*) ;;
    *) exec "$nup" "$@" ;;
esac
key=$(printf '%s\n' "$COLUMNS" "$NUP_OPTS" "$@" | cksum | tr ' ' -)
if [ ! -s "$dir/$key" ]; then
    "$nup" "$@" > "$dir/$key.$$" || { status=$?; cat "$dir/$key.$$"; exit $status; }
    mv "$dir/$key.$$" "$dir/$key"
fi
cat "$dir/$key"
END
    close $fh;
    chmod 0755, "$dir/nup";
    $ENV{PATH} = "$dir:$ENV{PATH}";
}

1;
