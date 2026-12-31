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

# MDEE_NUP: the command run in place of nup.  zup is given
# --no-auto-paginate, and the settings of the user for it are not used,
# as those of nup are not.  PDF is made by nup in any case.

use File::Temp qw(tempdir);
my $mdee = File::Spec->rel2abs('script/mdee');
my $test_md = File::Spec->rel2abs('t/test.md');
$ENV{XDG_CONFIG_HOME} = tempdir(CLEANUP => 1);
$ENV{HOME} = tempdir(CLEANUP => 1);
delete @ENV{grep /^(?:NUP|ZUP)_|^MDEE_/, keys %ENV};

my $bin = tempdir(CLEANUP => 1);
my $log = "$bin/log";
sub command {
    my($path, $body) = @_;
    open my $fh, '>', $path or die "$path: $!";
    print $fh "#!/bin/sh\n$body";
    close $fh;
    chmod 0755, $path;
}
for my $name (qw(nup zup)) {
    command("$bin/$name", <<"END");
printf '%s\\n' "$name args=[\$*] opts=[\${ZUP_OPTS-unset}] settings=[\${GETOPTEX_NO_USER_SETTINGS-unset}]" >> $log
case " \$* " in
*" --geometry "*)
    case " \$* " in
    *" -T "*|*.pdf*) d=pdf ;;
    *) d=tty ;;
    esac
    echo "device=\$d width=200 lines=24 panes=2 top=1 bottom=1 left=1 center=2 right=1 inset=1,1 span=96" ;;
*) cat > /dev/null ;;
esac
END
}

# what is run, a line for each
sub runs {
    my($env, @args) = @_;
    unlink $log;
    local %ENV = (%ENV, PATH => "$bin:$ENV{PATH}", COLUMNS => 200,
		  ZUP_OPTS => '-L', GETOPTEX_NO_USER_SETTINGS => 'foo', %$env);
    my $out = `$mdee @args 2>&1`;
    open my $fh, '<', $log or return ($out);
    ($out, map { chomp; $_ } <$fh>);
}

my @files = ($test_md, $test_md);
for my $value (undef, '', 'nup') {
    my $name = defined $value ? "MDEE_NUP='$value'" : 'no MDEE_NUP';
    my($out, @run) = runs({ defined $value ? (MDEE_NUP => $value) : () }, '-C2', @files);
    ok(@run, "$name: something is run");
    for (@run) {
	like($_, qr/^nup /, "$name: nup is run");
	unlike($_, qr/--no-auto-paginate/, "$name: with the same options");
	like($_, qr/settings=\[foo nup\]/, "$name: its settings are not read");
    }
}

for my $value ('zup', "$bin/zup") {
    # the layout, the geometry with it, and a single pane
    for my $args ('-C2', '-C2 --bs=box', '-C1 --pager=cat', '-V') {
	my $name = ($value =~ m{/} ? 'path' : $value) . " $args";
	my($out, @run) = runs({ MDEE_NUP => $value }, $args, @files);
	ok(@run, "$name: something is run");
	ok(@run > 1, "$name: also asked for the geometry") if $args =~ /^-C2/;
	for (@run) {
	    like($_, qr/^zup args=\[--no-auto-paginate /, "$name: zup is run");
	    like($_, qr/opts=\[unset\] settings=\[foo zup\]/, "$name: its settings are not read");
	}
    }
}

for my $settings (1, '*', 'zup') {
    my($out, @run) = runs({ MDEE_NUP => 'zup', GETOPTEX_NO_USER_SETTINGS => $settings }, '-C2', @files);
    like($run[0] // $out, qr/settings=\[\Q$settings\E\]/, "$settings is left as it is");
}

# PDF is made by nup
for my $args ('-T a4', '-o x.pdf', '-o x.PDF') {
    my($out, @run) = runs({ MDEE_NUP => 'zup' }, $args, $test_md);
    ok(@run, "$args: something is run");
    like($_, qr/^nup args=\[--document.*settings=\[foo nup\]/, "$args: nup is run") for @run;
}
{
    my($out, @run) = runs({ MDEE_NUP => 'zup' }, '-o', "$bin/x.txt", $test_md);
    ok(@run, '-o x.txt: something is run');
    like($_, qr/^zup /, '-o x.txt: zup is run') for @run;
}

{
    my($out, @run) = runs({ MDEE_NUP => 'no-such-zup' }, '-C2', @files);
    like($out, qr/^mdee: MDEE_NUP: no-such-zup: command not found$/m, 'no command: told');
    is(@run, 0, 'no command: nothing is run');
    ($out) = runs({ MDEE_NUP => 'no-such-zup' }, '--style=cat', $test_md);
    unlike($out, qr/MDEE_NUP/, 'no command: does not matter without nup');
}

# the pagers which are to show images are those of the command
{
    my $src = do { local(@ARGV, $/) = $mdee; <> };
    my($func) = $src =~ /^(image_pagers\(\) \{\n.*?^\}\n)/ms or die;
    my $ask = sub {
	my($command, %env) = @_;
	local %ENV = (%ENV, PAGER => 'p', %env);
	my $code = "image_pager() { printf '%s,' \"\$1\"; }\nnup=1 style=nup pager= pass_nup=()\n"
	    . "nup_command=($command)\n$func\nimage_pagers\n";
	open my $fh, '>', "$bin/ask.sh" or die;
	print $fh $code;
	close $fh;
	scalar `bash $bin/ask.sh`;
    };
    my %env = (NUP_PAGER => 'n', NUP_PAGE_PAGER => 'np', ZUP_PAGER => 'z', ZUP_PAGE_PAGER => 'zp');
    is($ask->('nup', %env), 'n,np,p,', 'pagers of nup');
    is($ask->('/bin/zup --no-auto-paginate', %env), 'z,zp,p,', 'pagers of zup');
    is($ask->('zup', NUP_PAGER => 'n'), 'less,p,', 'the default pager of zup');
}

done_testing;
