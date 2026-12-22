use v5.14;
use warnings;
use utf8;

use Test::More;
use File::Spec;
use Encode qw(decode_utf8);
use Text::ANSI::Fold::Util qw(ansi_width);

# Skip tests on platforms without bash or with old bash
BEGIN {
    my $bash_check = `bash --version 2>&1`;
    if ($? != 0) {
        plan skip_all => 'bash is not available on this system';
    }
    if ($bash_check =~ /version (\d+)\.(\d+)/) {
        my ($major, $minor) = ($1, $2);
        if ($major < 4 || ($major == 4 && $minor < 3)) {
            plan skip_all => "bash 4.3+ required (found $major.$minor)";
        }
    }
}

# Skip if getoptlong.sh is not available
BEGIN {
    my $check = `command -v getoptlong.sh 2>/dev/null`;
    if ($? != 0) {
        plan skip_all => 'getoptlong.sh is not available in PATH';
    }
}

my $mdee = File::Spec->rel2abs('script/mdee');
my $test_md = File::Spec->rel2abs('t/test.md');

# Isolate tests from user's ~/.config/mdee/config.sh, and from the
# startup file of the user (~/.mdeerc as well)
use File::Temp qw(tempdir);
my $empty_config = tempdir(CLEANUP => 1);
$ENV{XDG_CONFIG_HOME} = $empty_config;
$ENV{GETOPTEX_NO_USER_SETTINGS} = 'mdee';
# Do not ask the terminal for its background color: the reply of a
# busy terminal can come after termcolor gave up and shows up as input.
$ENV{TERM_LUMINANCE} = 100;
# Images are shown to a pipe, as the output of the tests: not on the
# terminal the tests run in, unless a test asks for it
delete @ENV{qw(TERM_PROGRAM TERM_PROGRAM_VERSION)};
$ENV{TERM} = 'xterm-256color' if ($ENV{TERM} // '') eq 'xterm-kitty';

# --refill, --no-refill and -r, the modes, and the default.  Each run of
# mdee takes some time: all the combinations are tried by the author, for
# a release and in CI, and only some of them when it is installed.
my $all = grep { $ENV{$_} } qw(AUTHOR_TESTING RELEASE_TESTING CI);

subtest q(refill option) => sub {
    my $out = `COLUMNS=200 $mdee -n --refill $test_md 2>&1`;
    like($out, qr/^greple .*refill=commonmark/m, q(--refill passes refill=commonmark to the md module));
    # the default: commonmark when the lines are folded
    for ([ '', 1 ], [ '-f', 0 ],
	 $all ? ([ '-p', 1 ], [ '-s cat', 1 ], [ '-s raw', 0 ], [ '--no-fold', 0 ], [ '-f --fold', 1 ]) : ()) {
	my($opt, $on) = @$_;
	for my $reverse ('', $all ? ('-r', '-rr') : ()) {
	    $out = `COLUMNS=200 $mdee -n $opt $reverse $test_md 2>&1`;
	    my $name = "default with '$opt $reverse': ";
	    ($reverse eq '-r' ? !$on : $on)
		? like($out, qr/^greple .*refill=commonmark/m, $name . 'on') : unlike($out, qr/refill=/, $name . 'off');
	}
    }
    $out = `$mdee --help 2>&1`;
    like($out, qr/\[no-\]refill/, q(--help shows --refill option));

    # no parser works: a pandoc that always fails on PATH, and a
    # CommonMark.pm and a Markdown/Perl.pm that die ahead in PERL5LIB;
    # --refill stops before running anything
    my $bin = tempdir(CLEANUP => 1);
    open my $fh, q(>), "$bin/pandoc" or die;
    print $fh "#!/bin/sh\nexit 1\n";
    close $fh;
    chmod 0755, "$bin/pandoc";
    open $fh, q(>), "$bin/CommonMark.pm" or die;
    print $fh "die q(not here);\n";
    close $fh;
    mkdir "$bin/Markdown";
    open $fh, q(>), "$bin/Markdown/Perl.pm" or die;
    print $fh "die q(not here);\n";
    close $fh;
    my $lib = join ':', $bin, grep { defined and length } $ENV{PERL5LIB};
    $out = `PATH=$bin:$ENV{PATH} PERL5LIB=$lib COLUMNS=200 $mdee -n --refill $test_md 2>&1`;
    isnt($? >> 8, 0, q(--refill fails without a parser));
    like($out, qr/requires .*pandoc/, q(the error names the parsers));
    unlike($out, qr/^greple/m, q(the pipeline is not shown));

    # default[refill] in config.sh
    my $tmpdir = tempdir(CLEANUP => 1);
    mkdir "$tmpdir/mdee";
    open $fh, q(>), "$tmpdir/mdee/config.sh" or die;
    print $fh "default[refill]=1\n";
    close $fh;
    $out = `XDG_CONFIG_HOME=$tmpdir COLUMNS=200 $mdee -n $test_md 2>&1`;
    like($out, qr/^greple .*refill=commonmark/m, q(default[refill]=1 turns refill on));
    $out = `XDG_CONFIG_HOME=$tmpdir COLUMNS=200 $mdee -n --no-refill $test_md 2>&1`;
    unlike($out, qr/refill=/, q(--no-refill overrides default[refill]));
    $out = `XDG_CONFIG_HOME=$tmpdir COLUMNS=200 $mdee -n -r $test_md 2>&1`;
    unlike($out, qr/refill=/, q(-r turns default[refill]=1 off));

    # --refill, --no-refill and -r in any order: the last of --refill
    # and --no-refill takes effect, and -r, the reverse of the default,
    # only when neither is given
    for my $default (0, 1) {
	my %env = (XDG_CONFIG_HOME => $default ? $tmpdir : tempdir(CLEANUP => 1));
	unless ($default) {
	    mkdir "$env{XDG_CONFIG_HOME}/mdee";
	    open my $fh, q(>), "$env{XDG_CONFIG_HOME}/mdee/config.sh" or die;
	    print $fh "default[refill]=none\n";
	}
	for my $seq ('-r', '--refill -r', '--no-refill -r',
		     $all ? ('--refill -r', '-r --refill', '--no-refill -r', '-r --no-refill',
		     '--refill -r --refill', '--no-refill -r -r', '-r -r', '-r -r -r',
		     '-r --refill -r --no-refill -r', '--refill --no-refill -r') : ()) {
	    my($given) = reverse grep { /^--/ } split ' ', $seq;
	    my $on = $given ? $given eq '--refill' : (() = $seq =~ /(?<!-)-r\b/g) % 2 ? !$default : $default;
	    $out = `XDG_CONFIG_HOME=$env{XDG_CONFIG_HOME} COLUMNS=200 $mdee -n $seq $test_md 2>&1`;
	    my $name = "default $default, $seq: " . ($on ? 'on' : 'off');
	    $on ? like($out, qr/^greple .*refill=commonmark/m, $name) : unlike($out, qr/refill=/, $name);
	}
    }
    open $fh, q(>), "$tmpdir/mdee/config.sh" or die;
    # a flag of getoptlong: empty is off, as --no-refill makes it
    print $fh "default[refill]=\n";
    close $fh;
    $out = `XDG_CONFIG_HOME=$tmpdir COLUMNS=200 $mdee -n $test_md 2>&1`;
    unlike($out, qr/refill=/, q(default[refill]= leaves refill off));
    $out = `XDG_CONFIG_HOME=$tmpdir COLUMNS=200 $mdee -n -r $test_md 2>&1`;
    like($out, qr/^greple .*refill=commonmark/m, q(-r turns default[refill]= on));

    # the modes
    my $mode = sub {
	my($default, $opt) = @_;
	open my $fh, q(>), "$tmpdir/mdee/config.sh" or die;
	print $fh "default[refill]=$default\n";
	close $fh;
	my $out = `XDG_CONFIG_HOME=$tmpdir COLUMNS=200 $mdee -n $opt $test_md 2>&1`;
	$out =~ /--refill: (.*)/ ? "error: $1" : $out =~ /[(,]refill=(\w+)/ ? $1 : '';
    };
    for ([ '', '--refill=commonmark', 'commonmark' ], [ '', '--refill=breaks', 'breaks' ],
	 [ '', '--refill=qiita', 'qiita' ], [ '', '--refill=zenn', 'zenn' ],
	 [ 'qiita', '', 'qiita' ], [ 'qiita', '--refill', 'commonmark' ], [ 'none', '', '' ],
	 [ 'qiita', '--refill=none', '' ], [ 'qiita', '--no-refill', '' ],
	 [ 'qiita', '-r', '' ], [ 'none', '-r', 'commonmark' ], [ 'none', '-r --refill=zenn', 'zenn' ]) {
	my($default, $opt, $expected) = @$_;
	is($mode->($default, $opt), $expected, "default[refill]=$default, $opt: '$expected'");
    }
    like($mode->('', '--refill=all'), qr/^error: .*not 'all'/, q(--refill=all is an error));
    like($mode->('xxx', ''), qr/^error: .*not 'xxx'/, q(default[refill]=xxx is an error));

    # fatchap adds lines, which puts the folding of refill off, so it
    # turns off the default but not the option
    open $fh, q(>), "$tmpdir/mdee/config.sh" or die;
    print $fh "default[refill]=1\n";
    close $fh;
    $out = `XDG_CONFIG_HOME=$tmpdir COLUMNS=200 $mdee -n -t fatchap $test_md 2>&1`;
    unlike($out, qr/refill=/, q(fatchap turns off default[refill]));
    $out = `XDG_CONFIG_HOME=$tmpdir COLUMNS=200 $mdee -n -t fatchap -r $test_md 2>&1`;
    like($out, qr/^greple .*refill=commonmark/m, q(-r turns refill on with fatchap, which turns the default off));
    $out = `XDG_CONFIG_HOME=$tmpdir COLUMNS=200 $mdee -n -t fatchap --no-refill $test_md 2>&1`;
    unlike($out, qr/refill=/, q(--no-refill works with fatchap));
    $out = `XDG_CONFIG_HOME=$tmpdir COLUMNS=200 $mdee -n -t warm $test_md 2>&1`;
    like($out, qr/^greple .*refill=commonmark/m, q(other themes leave default[refill]));
};

done_testing;
