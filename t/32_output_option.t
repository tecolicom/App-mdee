use v5.14;
use warnings;
use utf8;

use Test::More;
use File::Spec;
use Encode qw(decode_utf8);
use Text::ANSI::Fold::Util qw(ansi_width);

use lib '.';
use t::Full 'only';
use t::Nup;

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

# The options of the output of mdee: panes, width, devices, images, and
# what is kept in a pane

# Test: parallel option (files side by side)
subtest q(parallel option) => sub {
    my $help = `$mdee --help 2>&1`;
    like($help, qr/--parallel/, q(--help shows --parallel option));

    my $short = `COLUMNS=200 $mdee -ddn -V $test_md $test_md 2>&1`;
    like($short, qr/debug: nup .*-V .*--pane=2/, q(-V is the short form of --parallel));
    my $catv = `COLUMNS=200 $mdee -ddn --cat-v $test_md 2>&1`;
    like($catv, qr/run_cat_v/, q(--cat-v still works without a short option));

    my $two = `COLUMNS=200 $mdee -ddn --parallel $test_md $test_md 2>&1`;
    like($two, qr/debug: nup .*-V .*--pane=2 .*--column-opts --pages .*--$/m, q(--parallel runs nup -V with one pane per file));
    like($two, qr/fold_width=92\b/, q(--parallel folds to the pane width));

    my $three = `COLUMNS=300 $mdee -ddn --parallel $test_md $test_md $test_md 2>&1`;
    like($three, qr/--pane=3/, q(three files give three panes));
    # as many panes as fit, the rest going on below, as nup does
    my $fit = `COLUMNS=200 $mdee -ddn --parallel $test_md $test_md $test_md 2>&1`;
    like($fit, qr/-V --pane=2 /, q(three files on 200 columns give two panes));
    like($three, qr/fold_width=92\b/, q(fold width follows the pane count));

    my $pane = `COLUMNS=200 $mdee -ddn --parallel -C1 $test_md $test_md 2>&1`;
    like($pane, qr/-V .*--pane=1 .*--column-opts --pages/, q(-C overrides the pane count));

    my $one = `COLUMNS=200 $mdee -ddn --parallel $test_md 2>&1`;
    like($one, qr/debug: nup .*--no-lateral .*-V --pane=1 .*--column-opts --pages /, q(--parallel with a single file: a column in the same way));
    my $page = `COLUMNS=200 $mdee -ddn --parallel --paginate $test_md $test_md 2>&1`;
    like($page, qr/debug: nup .*--paginate .*-V/, q(--paginate is given to nup));
    unlike($two, qr/--paginate/, q(... and not without it));
    unlike(`COLUMNS=200 $mdee -ddn --paginate $test_md $test_md 2>&1`, qr/ --paginate/, q(... nor without --parallel));

    my $plain = `COLUMNS=200 $mdee -ddn $test_md $test_md 2>&1`;
    unlike($plain, qr/debug: nup .*-V/, q(without --parallel nup runs as before));
};

# Test: table keep option
subtest q(keep option) => sub {
    my $help = `$mdee --help 2>&1`;
    like($help, qr/--keep TYPE=WHAT/, q(--help shows --keep option));

    my $default = `COLUMNS=200 $mdee -ddn $test_md 2>&1`;
    unlike($default, qr/keep\.table=/, q(no keep.table parameter by default));
    my $head = `COLUMNS=200 $mdee -ddn --keep table=head $test_md 2>&1`;
    unlike($head, qr/keep\.table=/, q(--keep table=head is the default));

    for my $keep (qw(none row all)) {
	my $out = `COLUMNS=200 $mdee -ddn --keep table=$keep $test_md 2>&1`;
	like($out, qr/debug: greple .*keep\.table=$keep/, qq(--keep table=$keep is passed to the md module));
    }

    # only when tables are kept intact
    my $nonup = `COLUMNS=200 $mdee -ddn --no-nup --keep table=all $test_md 2>&1`;
    unlike($nonup, qr/keep\.table=/, q(--keep is not passed without nup));
    my $commas = `COLUMNS=200 $mdee -ddn --keep table=row,table=all $test_md 2>&1`;
    like($commas, qr/keep\.table=all/, q(--keep takes settings joined by commas, the last one wins));

    my $greple = sub { (`COLUMNS=200 $mdee -ddn @_ $test_md 2>&1` =~ /^(debug: greple .*)/m)[0] };
    like($greple->(), qr/keep\.heading-with=1\b/, q(a heading is kept with a line by default));
    like($greple->('--keep heading-with=5'), qr/keep\.heading-with=5\b/, q(--keep heading-with=5));
    like($greple->('--no-table --no-fold'), qr/keep\.heading-with=1\b/, q(keep.heading-with without tables and folding));
    unlike($greple->('--keep heading-with=0'), qr/keep\.heading-with/, q(--keep heading-with=0: not passed));
    unlike($greple->('--no-nup'), qr/keep\.heading-with/, q(keep.heading-with is not passed without nup));
    unlike($greple->('--cat-v'), qr/keep\.heading-with/, q(keep.heading-with is not passed with --cat-v));
    like($greple->(), qr/keep\.item-with=1\b/, q(a list item is kept with its description by default));
    like($greple->('--keep item-with=3'), qr/keep\.item-with=3\b/, q(--keep item-with=3));
    unlike($greple->('--keep item-with=0'), qr/keep\.item-with/, q(--keep item-with=0: not passed));
    unlike($greple->('--cat-v'), qr/keep\.item-with/, q(keep.item-with is not passed with --cat-v));
    like(scalar `$mdee -n --keep heading-with=x $test_md 2>&1`, qr/--keep: heading-with=N, a number of lines, expected/,
	 q(--keep heading-with=x is rejected));

    for my $keep (qw(header unknown)) {
	my $bad = `$mdee -n --keep table=$keep $test_md 2>&1`;
	like($bad, qr/--keep: table=none, row, head or all expected/, qq(--keep table=$keep is rejected));
    }
    my $type = `$mdee -n --keep code=all $test_md 2>&1`;
    like($type, qr/--keep: unknown type .code./, q(an unknown type is rejected));

    # default[keep] of config.sh, which the option overrides
    my $tmp = tempdir(CLEANUP => 1);
    mkdir "$tmp/mdee";
    open my $fh, q(>), "$tmp/mdee/config.sh" or die;
    print $fh "default[keep]=table=all\n";
    close $fh;
    my $config = `XDG_CONFIG_HOME=$tmp COLUMNS=200 $mdee -ddn $test_md 2>&1`;
    like($config, qr/debug: greple .*keep\.table=all/, q(default[keep] sets the default));
    my $option = `XDG_CONFIG_HOME=$tmp COLUMNS=200 $mdee -ddn --keep table=head $test_md 2>&1`;
    unlike($option, qr/keep\.table=/, q(--keep overrides default[keep]));
};

subtest q(image option) => sub {
    my $out = `$mdee -n --image=png,webp $test_md 2>&1`;
    isnt($? >> 8, 0, q(--image with an unknown type fails));
    like($out, qr/webp/, q(the error names the type));
    for my $opt ('--image', '--image=png', '--image=png,jpeg,gif,svg', '--no-image') {
	$out = `$mdee -n $opt $test_md 2>&1`;
	is($? >> 8, 0, qq($opt is accepted));
    }
    $out = `$mdee --help 2>&1`;
    like($out, qr/--\[no-\]image\[=/, q(--help shows the types of --image));

    # shown to a pipe, which may go to a pager; not to a file, where
    # the rows would stay without the image
    local $ENV{TERM_PROGRAM} = 'ghostty';
    $out = `$mdee -n --no-pager $test_md 2>&1`;
    like($out, qr/image_types=png:jpeg:gif:svg:mermaid/, q(images are shown to a pipe));
    my $file = "$empty_config/out";
    system "$mdee -n --no-pager $test_md > $file 2>&1";
    $out = do { open my $fh, '<', $file or die; local $/; <$fh> };
    unlike($out, qr/image_types=/, q(images are not shown to a file));

    # In Ghostty, kitty and iTerm2 (3.7.10 or later), which keep the
    # images for each screen, the images are sent again by less after it
    # switches to the alternate screen, in LESS_TERMCAP_ti; not without
    # images.
    # A stub of less tells LESS and the string.  Text::ANSI::Image 0.03
    # writes the sequences (resend).
    my $less = "$empty_config/less";
    open my $fh, '>', $less or die;
    print $fh qq(#!/bin/sh\n[ "\$1" = --version ] && { echo "less 700"; exit; }\n),
	qq(cat >/dev/null; echo "LESS=[\$LESS]"; printf 'ti=[%s]\\n' "\$LESS_TERMCAP_ti" | tr '\\033' '~'\n);
    close $fh;
    chmod 0755, $less;
    my $md = "$empty_config/img.md";
    symlink File::Spec->rel2abs('images'), "$empty_config/images" or die;
    open $fh, '>', $md or die;
    print $fh "![logo](images/3-column.png)\n";
    close $fh;
    my $pager = sub {
	my $env = shift;
	`env COLUMNS=80 $env LESS=-R PAGER=$less $mdee -p --config image_term=80x24:16x34,image_tty=/dev/null,image_width=100% @_ $md 2>&1`;
    };
    for my $t ('TERM_PROGRAM=ghostty', 'TERM=xterm-kitty',
	       'TERM_PROGRAM=iTerm.app TERM_PROGRAM_VERSION=3.7.10') {
	my $out = $pager->($t);
	like($out, qr/^LESS=\[-R\]$/m, qq(no -X: $t));
      SKIP: {
	    require Text::ANSI::Image;
	    Text::ANSI::Image->VERSION >= 0.03 or skip 'Text::ANSI::Image 0.03', 1;
	    like($out, qr/^ti=\[~\[\?1049h~_Ga=T,U=1,i=\d+,f=100,t=f,/m, qq(sent again by less: $t));
	}
    }
    like($pager->('TERM_PROGRAM=ghostty', '--no-image'), qr/^ti=\[\]$/m, q(not sent again without images));

    # --image-inline: the images are in the text, which less passes on
    # with LESSANSIOSCCHARS ("_*", less 715), in place of being sent
    # again in LESS_TERMCAP_ti; with an older less, as before
    for my $how (qw(file data rows)) {
	is(system("$mdee -n --image-inline=$how $md >/dev/null 2>&1") >> 8, 0, qq(--image-inline=$how is accepted));
    }
    $out = `$mdee -n --image-inline=other $md 2>&1`;
    isnt($? >> 8, 0, q(--image-inline with another fails));
    like($out, qr/--image-inline: file, data, rows or none/, q(the error tells them));
    mkdir "$empty_config/715";
    my $less715 = "$empty_config/715/less";
    open $fh, '>', $less715 or die;
    print $fh qq(#!/bin/sh\n[ "\$1" = --version ] && { echo "less 715"; exit; }\n),
	qq(grep -c "\$(printf '\\033')_Ga=T,U=1,i=[0-9]*,f=100,t=f," | sed 's/^/apc=/'\n),
	qq(echo "allow=[\$LESSANSIOSCALLOW]"\n),
	qq(echo "osc=[\$LESSANSIOSCCHARS]"; printf 'ti=[%s]\\n' "\$LESS_TERMCAP_ti" | tr '\\033' '~'\n);
    close $fh;
    chmod 0755, $less715;
    my $inline = sub {
	my $env = shift;
	`env COLUMNS=80 TERM_PROGRAM=ghostty LESS=-R $env PAGER=$less715 $mdee -p --config image_term=80x24:16x34,image_tty=/dev/null @_ $md 2>&1`;
    };
    $out = $inline->('', '--image-inline=file');
    like($out, qr/^osc=\[\]_\*\]$/m, q(--image-inline: less passes the APC on));
    like($out, qr/^ti=\[\]$/m, q(--image-inline: not sent again by less));
    # less takes an APC for an OSC of no number, 0, which it passes
    # on only when LESSANSIOSCALLOW has it
    like($out, qr/^allow=\[8,0\]$/m, q(--image-inline: less passes an OSC of no number on));
    like($inline->(q(LESSANSIOSCALLOW=52), q(--image-inline=file)), qr/^allow=\[52,0\]$/m,
	 q(--image-inline: after LESSANSIOSCALLOW of the user));
  SKIP: {
	require Text::ANSI::Image::kitty;
	Text::ANSI::Image::kitty->can('render_rows') or skip 'Text::ANSI::Image with inline', 1;
	like($out, qr/^apc=1$/m, q(--image-inline=file: the path in the text));
    }
    like($inline->('LESSANSIOSCCHARS=]P', '--image-inline=file'), qr/^osc=\[\]P_\*\]$/m,
	 q(--image-inline: after LESSANSIOSCCHARS of the user));
    like($inline->('', '--image-inline=file', '--no-image'), qr/^osc=\[\]$/m, q(--image-inline: nothing without images));
    # an older less does not pass them on: the images are sent as
    # they are without it, and again in LESS_TERMCAP_ti
    $out = `env COLUMNS=80 TERM_PROGRAM=ghostty LESS=-R PAGER=$less $mdee -n -p --image-inline=file $md 2>&1`;
    unlike($out, qr/image_inline=/, q(--image-inline: not with less 700));
    $out = $pager->('TERM_PROGRAM=ghostty', '--image-inline=file');
    like($out, qr/^LESS=\[-R\]$/m, q(--image-inline: no -r for less 700));
    unlike($out, qr/^ti=\[\]$/m, q(--image-inline: sent again with less 700));
    like(`$mdee -n --image-inline=none $md 2>&1`, qr/^greple /m, q(--image-inline=none is accepted));

    # An image is made to fit the pane, whose height is told by nup
    # with the number of rows or the height of a page
    my $pane = sub {
	`env TERM_PROGRAM=ghostty LESS=-R NUP_PAGER=$less715 NUP_PAGE_PAGER= PAGER=$less715 COLUMNS=200 $mdee -n @_ $md 2>&1`
	    =~ /image_types=.*?pane_height=(\d+)/ ? $1 : undef;
    };
    is($pane->('-C2'), undef, q(-C2: images as high as the terminal));
    is($pane->('-C2 -P20'), 20, q(-P20: the height of the panes));
    for my $rows ('-C2,2', '-C1,2', '-C2 -R2') {
	my($height) = `nup $rows --geometry` =~ /height=(\d+)/;
	is($pane->($rows), $height, "$rows: the height of the panes");
    }

    # The terminal tells its name, and whether it takes the images and
    # reads the files (MDEE_PROBE in place of asking it): its name is
    # believed before the environment, and with less 715 the images
    # are in the text, by their files or their data
    my $probe = sub {
	my($probe, $env, @opt) = @_;
	`env -u TERM_PROGRAM -u TERM_PROGRAM_VERSION -u HERDR_ENV TERM=xterm-256color COLUMNS=80 LESS=-R $env MDEE_PROBE='$probe' $mdee -n -p --config image_term=80x24:16x34,image_tty=/dev/null @opt $md 2>&1`;
    };
    my $l715 = "PAGER=$less715";
    like($probe->('iTerm2:3.7.10:1:1', $l715), qr/image_inline=file/, q(probe: by the files, read by the terminal));
    like($probe->('iTerm2:3.7.10:1:0', $l715), qr/image_inline=data/, q(probe: by the data, on another machine));
    like($probe->('ghostty:1.2.3:1:1', $l715), qr/image_inline=file/, q(probe: Ghostty));
    like($probe->('kitty:0.39.1:1:0', $l715), qr/image_inline=data/, q(probe: kitty));
    like($probe->('iTerm2:3.7.10:1:1', $l715, '--image-inline=rows'), qr/image_inline=rows/, q(probe: --image-inline given));
    $out = $probe->('iTerm2:3.7.10:1:1', $l715, '--image-inline=none');
    like($out, qr/image_types=/, q(probe: none, images shown));
    unlike($out, qr/image_inline=/, q(probe: none, not in the text));
    $out = $probe->('iTerm2:3.7.10:1:1', "PAGER=$less");
    like($out, qr/image_types=/, q(probe: less 700, images shown));
    unlike($out, qr/image_inline=/, q(probe: less 700, not in the text));
    unlike($probe->('iTerm2:3.7.2:1:1', $l715), qr/image_types=/, q(probe: iTerm2 before 3.7.3));
    unlike($probe->('ghostty:1.2.3:0:0', "TERM_PROGRAM=ghostty $l715"), qr/image_types=/,
	   q(probe: no images when the terminal does not take them));
    unlike($probe->('WezTerm:20240203:1:1', $l715), qr/image_types=/, q(probe: another terminal));
    # no name: the environment decides, and the terminal still tells
    # whether it takes the images
    $out = $probe->('::1:0', "TERM_PROGRAM=ghostty $l715");
    like($out, qr/image_inline=data/, q(probe: no name, Ghostty by the environment));
    $out = $probe->('::0:0', "TERM_PROGRAM=ghostty $l715");
    like($out, qr/image_types=/, q(probe: no name nor images, Ghostty by the environment));
    unlike($out, qr/image_inline=/, q(probe: no name nor images, not in the text));
    unlike($probe->('::1:1', $l715), qr/image_types=/, q(probe: no name, no terminal by the environment));
    # herdr does not tell its name, and takes the images with
    # kitty_graphics of its configuration
    like($probe->('::1:1', "HERDR_ENV=1 $l715"), qr/image_inline=data/, q(probe: herdr which takes the images));
    like($probe->('kitty:0.39.1:1:1', "HERDR_ENV=1 $l715"), qr/image_inline=data/, q(probe: herdr by the data, which drops a large file));
    unlike($probe->('::0:0', "HERDR_ENV=1 $l715"), qr/image_types=/, q(probe: herdr without kitty_graphics));
    # not asked in a terminal of another program, as screen, nor in one
    # which does not know the sequences: as when it does not answer
    for my $env ('STY=1.pts-0.host', 'INSIDE_EMACS=29.1,comint',
		  'TERM=linux', 'TERM=dumb') {
	unlike($probe->('iTerm2:3.7.10:1:1', "$env $l715"), qr/image_types=/, "probe: not asked with $env");
    }

    # In tmux, which is asked in place of the terminal: a stub which
    # gives the answer in TMUX_ANSWER, and writes the options set
    mkdir "$empty_config/tmux";
    open $fh, '>', "$empty_config/tmux/tmux" or die;
    print $fh <<'END';
#!/bin/sh
case $1 in
    display-message) echo "$TMUX_ANSWER" ;;
    show-options)    echo "$TMUX_OWN" ;;
    set-option)      echo "$*" >> "$TMUX_LOG" ;;
esac
END
    close $fh;
    chmod 0755, "$empty_config/tmux/tmux";
    my $log = "$empty_config/tmux/log";
    my $set = sub { open my $in, '<', $log or return ''; local $/; <$in> };
    my $tmux = sub {
	my($answer, $env, @opt) = @_;
	unlink $log;
	`env -u MDEE_TMUX PATH=$empty_config/tmux:\$PATH TMUX=/x,1,0 TMUX_PANE=%7 TMUX_LOG=$log TMUX_ANSWER='$answer' TERM_PROGRAM=tmux COLUMNS=80 LESS=-R $l715 $env $mdee -p --config image_term=80x24:16x34,image_tty=/dev/null @opt $md 2>&1`;
    };
    for my $type ('iTerm2 3.7.11', 'ghostty 1.3.1', 'kitty(0.45.0)') {
	$out = $tmux->("$type|256,RGB,title|on", '', '-n');
	like($out, qr/image_types=.*image_tmux=1/, "tmux: $type");
	unlike($out, qr/image_inline=/, "tmux: $type, not in the text");
    }
    unlike($tmux->('iTerm2 3.7.11|256,RGB|on', '', '-n', '--image-inline=data'), qr/image_inline=/, 'tmux: --image-inline has no effect');
    unlike($tmux->($_->[0], '', '-n'), qr/image_types=/, "tmux: not $_->[1]") for
	[ 'iTerm2 3.7.2|256,RGB|on',   'iTerm2 before 3.7.3' ],
	[ 'ghostty 1.3.1|256,title|on', 'without RGB' ],
	[ 'WezTerm 20240203|RGB|on',   'another terminal' ],
	[ '|RGB|on',                   'a terminal of no name' ];
    unlike($tmux->('ghostty 1.3.1|RGB|on', 'TERM_PROGRAM=ghostty TMUX_PANE='), qr/image_types=/, 'tmux: not by the environment');
    is($set->(), '', 'tmux: allow-passthrough is left when it is on');
    $tmux->('ghostty 1.3.1|RGB|off', '', '-n');
    is($set->(), '', 'tmux: ... and by dry-run');
    $tmux->('ghostty 1.3.1|RGB|off', '');
    is($set->(), "set-option -p -t %7 allow-passthrough on\nset-option -pu -t %7 allow-passthrough\n",
       'tmux: allow-passthrough is turned on, and put back');
    $tmux->('ghostty 1.3.1|RGB|off', 'TMUX_OWN=off');
    like($set->(), qr/ on\n.* allow-passthrough off\n\z/, 'tmux: ... to that of the pane');
    # in the container, MDEE_TMUX has the answer
    my $given = sub { `env TMUX=/x,1,0 MDEE_TMUX='$_[0]' COLUMNS=80 LESS=-R $l715 $mdee -n -p --config image_term=80x24:16x34 $md 2>&1` };
    like($given->('libghostty::1:0'), qr/image_tmux=1/, 'tmux: MDEE_TMUX');
    like($given->('iTerm2:3.7.11:1:1'), qr/image_tmux=file/, 'tmux: by the files, read by the terminal');
    unlike($given->($_), qr/image_types=/, "tmux: MDEE_TMUX=$_, no images") for '', 'libghostty::0:0', 'iTerm2:3.7.2:1:1';
};

# Test: output width option (-w) and --fold-width
subtest q(pane option with rows) => sub {
    my $run = sub { my $opt = shift; scalar `COLUMNS=200 $mdee -ddn $opt $test_md 2>&1` };

    my $cr = $run->('-C2,2');
    like($cr, qr/debug: nup .*--pane=2,2/, q(-C2,2 gives nup the columns and the rows));
    like($cr, qr/fold_width=92\b/, q(-C2,2 folds for two columns));

    like($run->('-C3'), qr/debug: nup .*--pane=3(?: |$)/m, q(-C3 is the columns alone));
    for my $opt ('-C1,2', '-C1 -R2', '-C1 --row=2', '-G1x2 -w80') {
        my $out = $run->($opt);
        like($out, qr/debug: stages: run_greple run_nup$/m, "$opt: nup");
        unlike($out, qr/--no-paginate|--no-pager|--bs none/, "$opt: pages by nup, not in a single column");
    }
    like($run->('-C2,2 -w 180'), qr/debug: nup .*--pane=2,2 -w 180 /,
         q(the rows are kept with -w));
    like($run->('-C2,3 -R1'), qr/debug: nup .*-R 1 .*--pane=2,3/,
         q(-R is given to nup with -C C,R));

    for my $bad (q(2x2), q(a), q(,2), q(2,)) {
        like($run->("-C$bad"), qr/\Q$bad\E: invalid argument/, qq(-C$bad is an error));
    }
};

subtest q(-1 .. -9 as -C1 .. -C9) => sub {
    my $run = sub { my $opt = shift; scalar `COLUMNS=200 $mdee -ddn $opt $test_md 2>&1` };

    my $two = $run->(q(-2));
    like($two, qr/debug: nup .*--pane=2(?: |$)/m, q(-2 gives nup two columns));
    like($two, qr/fold_width=92\b/, q(-2 folds for two columns, as -C2));
    like($run->(q(-3)), qr/debug: nup .*--pane=3(?: |$)/m, q(-3 is -C3));
    like($run->(q(-2 -C3)), qr/debug: nup .*--pane=3(?: |$)/m, q(the last one counts: -2 -C3));
    like($run->(q(-C3 -2)), qr/debug: nup .*--pane=2(?: |$)/m, q(the last one counts: -C3 -2));
    unlike($run->(q(--no-pane2)), qr/--pane=/, q(--no-pane2 gives nothing));
};

subtest q(output width option) => sub {
    my $help = `$mdee --help 2>&1`;
    like($help, qr/--fold-width/, q(--help shows --fold-width option));

    my $two = `COLUMNS=300 $mdee -ddn -w 180 $test_md 2>&1`;
    like($two, qr/debug: nup .*--pane=2 -w 180 /, q(-w gives nup the pane count and the width));
    like($two, qr/fold_width=82\b/, q(fold width is derived from -w and the pane count));
    like($two, qr/table_width=86\b/, q(table width is the fold width and the run-in width));
    like($two, qr/image_room=4\b/, q(images are centered over the run-in width too));

    my $one = `COLUMNS=300 $mdee -ddn -w 100 $test_md 2>&1`;
    like($one, qr/debug: nup .*--pane=1 -w 100 --column-opts --pages .*--$/m, q(single column passes -w and --pages));
    like($one, qr/fold_width=96\b/, q(single column fold width is -w minus the run-in, without the border));

    my $par = `COLUMNS=300 $mdee -ddn -V -w 180 $test_md $test_md 2>&1`;
    like($par, qr/debug: nup .*-V --pane=2 -w 180 --column-opts --pages .*--$/m, q(--parallel passes -w));
    like($par, qr/fold_width=82\b/, q(--parallel fold width follows -w));
    like(`COLUMNS=300 $mdee -ddn -V -w 140 $test_md $test_md 2>&1`, qr/-V --pane=1 /,
         q(--parallel with -w 140 gives one pane));

    my $cat = `COLUMNS=300 $mdee -ddn -s cat -w 40 $test_md 2>&1`;
    like($cat, qr/fold_width=40\b/, q(without nup -w is the fold width));
    unlike($cat, qr/image_room=/, q(no room for images when -w is the fold width));

    my $fold = `COLUMNS=300 $mdee -ddn -w 180 --fold-width=60 $test_md 2>&1`;
    like($fold, qr/fold_width=60\b/, q(--fold-width overrides the derived fold width));
    like($fold, qr/table_width=60\b/, q(--fold-width also sets the table width));
    unlike($fold, qr/image_room=/, q(no room for images with --fold-width));
    like($fold, qr/debug: nup .* -w 180 /, q(--fold-width keeps the output width));

    my $plain = `COLUMNS=300 $mdee -ddn $test_md 2>&1`;
    unlike($plain, qr/debug: nup .*-w /, q(without -w nup gets no width));
    like($plain, qr/fold_width=92\b/, q(without -w the fold width comes from the terminal));
};

subtest q(tables kept intact) => sub {
    my $nup = `COLUMNS=300 $mdee -ddn -w 180 $test_md 2>&1`;
    like($nup, qr/intact=table\b/, q(with nup the md module joins the rows of tables));
    like($nup, qr/debug: nup .* -w 180 --column-opts --intact --$/m, q(with nup ansicolumn gets --intact));
    my $plain = `COLUMNS=300 $mdee -ddn $test_md 2>&1`;
    like($plain, qr/debug: nup .* --column-opts --intact --$/m, q(--intact is given by --column-opts when there is no other option));

    for my $opt (q(-s cat), q(--cat-v), q(--no-fold), q(--no-table)) {
        my $out = `COLUMNS=300 $mdee -ddn -w 180 $opt $test_md 2>&1`;
        unlike($out, qr/intact=table/, qq($opt: tables are not joined));
        unlike($out, qr/--intact/, qq($opt: no --intact));
    }
    my $catv = `COLUMNS=300 $mdee -ddn -w 180 --cat-v $test_md 2>&1`;
    like($catv, qr/table_width=82\b/, q(without --intact the table width is the fold width));
    my $fw = `COLUMNS=300 $mdee -ddn -w 180 --fold-width=60 $test_md 2>&1`;
    like($fw, qr/table_width=60\b/, q(a fold width given is the table width, with --intact too));
};

# Test: a single pane, which goes to the pager without pages, has no
# border, unless --bs is given, and the text is as wide as the screen
# but the run-in
subtest q(border of one pane) => sub {
    my $one = `COLUMNS=100 $mdee -n $test_md 2>&1`;
    like($one, qr/^ *\| nup .*--no-paginate .*--bs none /m, q(one pane: --bs none));
    like($one, qr/fold_width=96\b/, q(one pane: the fold width is the screen but the run-in));
    like($one, qr/table_width=100\b/, q(one pane: the table width is the screen));
    my $given = `COLUMNS=100 $mdee -n --bs round-box $test_md 2>&1`;
    like($given, qr/^ *\| nup .*--bs round-box /m, q(one pane: --bs given));
    unlike($given, qr/--bs none/, q(one pane: no none with --bs given));
    like($given, qr/fold_width=92\b/, q(one pane with --bs: the border is left out of the width));
    my $two = `COLUMNS=200 $mdee -n $test_md 2>&1`;
    unlike($two, qr/--bs none/, q(two panes: the border of nup));
    my $forced = `COLUMNS=100 $mdee -n --nup $test_md 2>&1`;
    unlike($forced, qr/--bs none/, q(one pane with --nup: the border of nup));
    like($forced, qr/fold_width=92\b/, q(one pane with --nup: the border is left out of the width));
};

# Test: --lateral (-L) gives nup --lateral
subtest q(lateral option) => sub {
    my $help = `$mdee --help 2>&1`;
    like($help, qr/--\[no-\]lateral/, q(--help shows --lateral option));

    my $short = `COLUMNS=300 $mdee -ddn -L $test_md 2>&1`;
    like($short, qr/debug: nup .*--lateral/, q(-L gives nup --lateral));
    my $long = `COLUMNS=300 $mdee -ddn --lateral $test_md 2>&1`;
    like($long, qr/debug: nup .*--lateral/, q(--lateral gives nup --lateral));
    my $plain = `COLUMNS=300 $mdee -ddn $test_md 2>&1`;
    unlike($plain, qr/--lateral/, q(without it nup gets no --lateral));
    # each file is a row of its own, as nup makes of files
    my $rows = qr/debug: nup .*--column-opts.* --pages /;
    unlike($long, $rows, q(one file: one row));
    like(`COLUMNS=300 $mdee -ddn --lateral $test_md $test_md 2>&1`, $rows, q(two files: a row for each));
    like(`COLUMNS=300 $mdee -ddn --lateral --no-table $test_md $test_md 2>&1`, $rows, q(... also with --no-table));
    like(`COLUMNS=300 $mdee -ddn $test_md $test_md 2>&1`, $rows, q(... and without --lateral));

    # a single pane has nothing to put on the right, and goes to the
    # pager as without -L, unless --nup is given
    my $one = `COLUMNS=100 $mdee -ddn -L $test_md 2>&1`;
    unlike($one, qr/--lateral/, q(-L with one pane gives nup no --lateral));
    like($one, qr/--no-paginate/, q(-L with one pane goes to the pager));
    my $forced = `COLUMNS=100 $mdee -ddn -L --nup $test_md 2>&1`;
    like($forced, qr/debug: nup .*--lateral/, q(-L --nup with one pane gives nup --lateral));
    unlike($forced, qr/--no-paginate/, q(-L --nup with one pane does not go to the pager directly));

    # with the number of rows, the screen shows as many files
    for my $with ('-C3,2', '-C3 -R2', '-G3x2', '-C1,2') {
        my $out = `COLUMNS=300 $mdee -ddn -L $with $test_md $test_md 2>&1`;
        like($out, qr/debug: nup .*--lateral/, "-L $with gives nup --lateral");
        like($out, $rows, "-L $with: a row for each file");
    }

    # with --parallel, the screen shows as many files as fit, and the
    # rest go on to the right; not more panes than files
    my $pane = sub { `COLUMNS=$_[0] $mdee -ddn $_[1] 2>&1` =~ /debug: nup .* -V --pane=(\d+) / ? $1 : '' };
    my @five = ($test_md) x 5;
    is($pane->(200, "-LV @five"), 2, q(-LV with five files shows the panes that fit));
    is($pane->(300, "-LV $test_md $test_md"), 2, q(-LV shows no more panes than files));
    is($pane->(200, "-LV -C3 @five"), 3, q(-LV with -C3 shows three));
    is($pane->(200, "-V @five"), 2, q(-V without -L is the same));
    unlike(`COLUMNS=300 $mdee -ddn -LV -w 180 $test_md $test_md 2>&1`, qr/--lateral/, q(nup puts them in one row by itself, with -w too));

    my $width = `COLUMNS=300 $mdee -ddn -L -w 180 $test_md 2>&1`;
    like($width, qr/--lateral cannot be used with --width/, q(-L with -w is an error));

    my $tmpdir = File::Temp->newdir;
    my $config_dir = "$tmpdir/mdee";
    mkdir $config_dir or die;
    my $config = sub {
        open my $fh, '>', "$config_dir/config.sh" or die;
        print $fh @_;
        close $fh;
    };
    my $run = sub { `COLUMNS=300 XDG_CONFIG_HOME=$tmpdir $mdee -ddn --mode=light $_[0] 2>&1` };

    $config->("default[lateral]=1\n");
    like($run->($test_md), qr/debug: nup .*--lateral/, q(default[lateral]=1 gives nup --lateral));
    unlike($run->("--no-lateral $test_md"), qr/--lateral/, q(--no-lateral overrides default[lateral]));
    unlike($run->("-w 180 $test_md"), qr/--lateral/, q(default[lateral] is left out with -w));
    unlike($run->("-C2,2 $test_md"), qr/--lateral/, q(default[lateral] is left out with rows));
    unlike($run->("-R2 $test_md"), qr/--lateral/, q(default[lateral] is left out with -R));
    unlike($run->("-V $test_md $test_md"), qr/--lateral/, q(default[lateral] makes no difference with --parallel));
    unlike(`COLUMNS=100 XDG_CONFIG_HOME=$tmpdir $mdee -ddn --mode=light $test_md 2>&1`, qr/--lateral/,
           q(default[lateral] is left out with one pane));

    $config->("default[lateral]=1\ndefault[width]=180\n");
    my $both = $run->($test_md);
    like($both, qr/debug: nup .*--lateral/, q(default[lateral] wins over default[width]));
    unlike($both, qr/debug: nup .*-w 180/, q(default[width] is not used with --lateral));
};

# Test: output device (-T) and output file (-o)
subtest 'device and output' => sub {
    plan skip_all => 'ansi2pdf 0.1.3 is not available'
        unless (`ansi2pdf --geometry -p a4p 2>/dev/null` // '') =~ /^\d+ \d+$/;
    plan skip_all => 'nup 2.04 is not available'
        unless (`NUP_OPTS= nup -T a4p --geometry 2>/dev/null </dev/null` // '') =~ /^device=pdf /;
    my $geom = sub {
        my($cols) = `ansi2pdf -C1 --no-border -L @_ --geometry` =~ /^(\d+) /;
        $cols;
    };
    my $fold = sub { my($cols, $panes) = @_; my $w = int($cols / $panes) - 4 - 4; qr/fold_width=$w\b/ };
    my $run = sub { my $opt = shift; `COLUMNS=100 TERM_LUMINANCE=10 $mdee -d --dryrun $opt $test_md 2>&1` };

    # the paper takes the place of the terminal
    my $a4 = $run->('-T a4');
    my $w = $geom->('-p a4');
    cmp_ok($w, '>', 170, 'A4 in landscape has room for two panes');
    like($a4, qr/\| nup .*-T a4\b/, '-T is given to nup');
    like($a4, $fold->($w, 2), '-T a4: the fold width comes from the paper');
    like($a4, qr/mode=light/, '-T a4: light mode on paper');
    unlike($a4, qr/less/, '-T a4: no pager');
    like($run->('-T a4 --mode=dark'), qr/mode=dark/, '--mode is kept');

    # images on paper: ansi2pdf draws them, told of their files by the
    # rows; nothing goes to the terminal, which is not asked either
    my($lines) = `ansi2pdf -C1 --no-border -L -p a4 --geometry` =~ /^\d+ (\d+)/;
    like($a4, qr/image_types=png:jpeg:gif:mermaid,image_osc=1,image_tty=\/dev\/null,image_term=${w}x${lines}:10x24\b/,
         '-T a4: images for ansi2pdf, which does not draw SVG');
    unlike($run->('-T a4 --image=svg'), qr/image_(?!room)/, '-T a4 --image=svg: no images');
    unlike($run->('-T a4 --no-image'), qr/image_(?!room)/, '-T a4 --no-image: no images');

    # one pane goes through nup as well
    my $a4p = $run->('-T a4p');
    my $wp = $geom->('-p a4p');
    cmp_ok($wp, '<', 170, 'A4 in portrait has room for one pane');
    like($a4p, qr/\| nup .*-T a4p\b/, '-T a4p is given to nup');
    like($a4p, $fold->($wp, 1), '-T a4p: the fold width comes from the paper');
    unlike($a4p, qr/--no-paginate|less/, '-T a4p: nup prints the single pane');

    # -o, and PDF by the name
    my $o = $run->('-o out.pdf');
    like($o, qr/\| nup .*-o out\.pdf\b/, '-o is given to nup');
    like($o, $fold->($geom->(), 2), '-o out.pdf: the default paper');
    like($o, qr/mode=light/, '-o out.pdf: light mode');

    # lines of a page and columns
    my $w80 = $geom->('-p a4 -l 80');
    like($run->('-T a4 -P 80'), $fold->($w80, int($w80 / 85)), '-P sets the lines of a sheet');
    like($run->('-T a4 -P 40 -G 2x2'), $fold->($w80, int($w80 / 85)), '-P with rows');
    like($run->('-T a4 -P 40 -R 2'), $fold->($w80, int($w80 / 85)), '-P with -R');
    like($run->('-T a4 -w 300 -C3'), $fold->(300, 3), '-w is kept');

    # the terminal
    my $tty = $run->('-T tty');
    like($tty, qr/mode=dark/, '-T tty: mode of the terminal');
    like($tty, qr/fold_width=96\b/, '-T tty: one pane, the width of the terminal without the border');
    my $txt = $run->('-o out.txt');
    like($txt, qr/\| nup .*-o out\.txt\b/, '-o out.txt is given to nup');
    like($txt, qr/mode=dark/, '-o out.txt: mode of the terminal');
    unlike($txt, qr/--no-paginate|less/, '-o out.txt: no pager');

    # errors
    like($run->('-T a4 -f'), qr/need|nup/i, '-T needs nup');
    isnt($? >> 8, 0, '-T with -f fails');
    $run->('-T nosuch');
    isnt($? >> 8, 0, 'unknown paper fails');
};

done_testing;
