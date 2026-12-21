use v5.14;
use warnings;
use Test::More;
use File::Spec;
use File::Temp qw(tempdir);

use lib '.';
use t::Util;

BEGIN {
    plan skip_all => 'getoptlong.sh is not available in PATH'
        if system('command -v getoptlong.sh >/dev/null 2>&1') != 0;
}

# The fold width is the width of a pane inside the border, which nup
# tells by --geometry (span), less the run-in width: it follows the
# border style.

my $mdee = File::Spec->rel2abs('script/mdee');
my $test_md = File::Spec->rel2abs('t/test.md');
$ENV{XDG_CONFIG_HOME} = tempdir(CLEANUP => 1);
$ENV{GETOPTEX_NO_USER_SETTINGS} = 'mdee';
$ENV{TERM_LUMINANCE} = 100;

sub fold_width {
    my $out = `COLUMNS=300 $mdee -ddn @_ $test_md 2>&1`;
    my($w) = $out =~ /fold_width=(\d+)/ or diag $out;
    $w;
}

subtest 'border style' => sub {
    plan skip_all => 'nup does not tell the width of a pane'
        unless (`nup -w80 -C2 --geometry 2>/dev/null </dev/null` // '') =~ / span=\d+/;
    is fold_width('-w 80 -C2'), 33, 'heavy-box: 37 less the run-in 4';
    is fold_width('-w 80 -C2 --bs=frame:rbc'), 34, 'frame:rbc: 38 less 4';
    is fold_width('-w 80 -C2 --bs=c-box'), 29, 'c-box: 33 less 4';
    is fold_width('-w 80 -C2 --bs=none'), 36, 'no border: 40 less 4';
    is fold_width('-w 80 -C1'), 76, 'one pane without the border: 80 less 4';
    is fold_width('-w 80 -C1 --bs=frame:rbc'), 75, 'one pane with --bs: 79 less 4';
    is fold_width('-w 80 -C2 --runin=2'), 35, 'the run-in given';
};

# The settings of the user for nup do not change the geometry: NUP_OPTS
# is cleared before nup is asked
subtest 'NUP_OPTS' => sub {
    plan skip_all => 'nup does not tell the width of a pane'
        unless (`nup -w80 -C2 --geometry 2>/dev/null </dev/null` // '') =~ / span=\d+/;
    local $ENV{NUP_OPTS} = '--bs=c-box';
    is fold_width('-w 80 -C2'), 33, 'heavy-box with NUP_OPTS';
};

done_testing;
