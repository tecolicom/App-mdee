use v5.14;
use warnings;
use utf8;
use open qw(:std :encoding(utf-8));
use Test::More;
use Encode qw(encode_utf8);
use File::Temp qw(tempdir);

use lib '.';
use t::Util;

use_ok('App::Greple::md::expand');

my $dir = tempdir(CLEANUP => 1);

sub expand {
    my($text, $command, $name) = @_;
    local $ENV{MDEE_EXPAND} = encode_utf8(join '', map { "$_=$command->{$_}\036" } sort keys %$command);
    my $file = "$dir/" . ($name // 'doc.md');
    utf8::encode($file) if utf8::is_utf8($file);
    if (not -e $file) { open my $fh, '>', $file or die; close $fh }
    local $_ = $text;
    App::Greple::md::expand::expand('App::Greple::Common::FILELABEL' => 0,
        App::Greple::Common::FILELABEL() => $file);
    $_;
}

my %up = (up => q{f() { tr a-z A-Z; }; f});
is(expand("a\n\n```up\nb\n```\n\nc\n", \%up), "a\n\nB\n\nc\n", 'a language');
is(expand("```{.up #x k=\"v\"}\nb\n```\n", \%up), "B\n", 'a class of pandoc');
is(expand("~~~ up\nb\n~~~~\n", \%up), "B\n", 'tildes');
is(expand("```up\nb\n```", \%up), "B\n", 'no newline at the end');
is(expand("a\n```up\nb\n```\nc\n", \%up), "a\n\nB\n\nc\n", 'empty lines put around it');
is(expand("```up\nb\n```\n```up\nc\n```\n", \%up), "B\n\nC\n", 'one after another');
is(expand("  ```up\n  b\n    c\n  ```\n", \%up), "B\n  C\n", 'an indented fence');
is(expand("```up\nあb\n```\n", \%up), "あB\n", 'Japanese');

for (
    [ "```{.upx}\nb\n```\n",                'another class' ],
    [ "```{.x k=\".up\"}\nb\n```\n",        'a class in a value' ],
    [ "````markdown\n```up\nb\n```\n````\n", 'in a code block' ],
    [ "<!--\n```up\nb\n```\n-->\n",         'in a comment' ],
    [ "```up\nb\n",                         'not closed' ],
    [ "    ```up\n    b\n    ```\n",        'indented code' ],
) {
    my($text, $name) = @$_;
    is(expand($text, \%up), $text, "not expanded: $name");
}
is(expand("```up\nb\n```\n", {}), "```up\nb\n```\n", 'no command');

my %arg = (x => q{printf '%s\n'});
is(expand("```{.x a=\"b c\" d='\$(e)'}\n```\n", \%arg), "{.x a=\"b c\" d='\$(e)'}\ndoc.md\n", 'the arguments');
is(expand("```{.x あ=い}\n```\n", \%arg, '文書.md'), "{.x あ=い}\n文書.md\n", 'the arguments in Japanese');
{
    open my $fh, '>', "$dir/data" or die; print $fh "DATA\n"; close $fh;
    is(expand("```x\n```\n", { x => 'cat data #' }), "DATA\n", 'in the directory of the file');
}

# blocks made by a command
is(expand("```x\n```\n", { x => q{printf '~~~up\nb\n~~~\n' #}, %up }), "B\n", 'a block in the output');
like(expand("```x\n```\n", { x => q{printf 'a\n\n~~~x\n~~~\n' #} }), qr/\A(?:a\n\n){5}~~~x\n~~~\n\z/, 'not for ever');

is(expand("```{.x define=a}\n```\n", { x => 'true' }), "<!-- {.x define=a} -->\n", 'no output');
is(expand("```{.x a=-->}\n```\n", { x => 'true' }), "<!-- {.x a=->} -->\n", 'no end of a comment in it');
is(expand("```x\n```\n", { x => q{printf 'a\033]0;title\007\033[31mb\033[m\n' #} }) =~ s/title//r,
    "a\e[31mb\e[m\n", 'control sequences removed, but colors') if defined &App::Greple::md::remove_controls;

# errors
is(expand("```x\nb\n```\nc\n", { x => q{printf 'Warning: a\n\n====\nError: b\nc\n' >&2; false} }),
    "~~~ x error\nError: b\nc\n~~~\n\n```x\nb\n```\n\nc\n", 'the block as it is, and the error');
is(expand("```x\n```\n", { x => 'exit 3 #' }), "~~~ x error\nexit status 3\n~~~\n\n```x\n```\n", 'no message');
like(expand("```x\n```\n", { x => '/no/such/command' }), qr/\A~~~ x error\n.*command.*\n~~~\n\n```x\n/, 'no command');

# through greple: tables are formatted, controls are removed
{
    local $ENV{MDEE_EXPAND} = "t=printf '| a | b |\\n|--|--|\\n| 1 | long |\\n\\033]0;TITLE\\007' #\036";
    open my $fh, '>', "$dir/t.md" or die; print $fh "# T\n\n```t\n```\n"; close $fh;
    my $out = run("-Mmd --begin '&expand' -- --filter $dir/t.md")->stdout;
    unlike($out, qr/TITLE/, 'no control sequence');
    $out =~ s/\e\[[\d;:]*[mK]//g;
    like($out, qr/1\s*│\s*long/, 'a table is formatted');
}

# an error in a box, in place of its code block
{
    my $show = sub {
        my($config, $text) = @_;
        local $ENV{MDEE_EXPAND} = "t=echo 'Error: <b>' >&2; echo '# c' >&2; false #\036";
        open my $fh, '>', "$dir/e.md" or die; print $fh $text; close $fh;
        run("-Mmd::config($config) --begin '&expand' -- --filter $dir/e.md")->stdout =~ s/\e\[[\d;:]*[mK]//gr;
    };
    my $box = qr/^\S+ t \S+ ?\n\S+ Error: <b> .*\n\S+ # c .*\n\S+\n/m;
    my $out = $show->('fold=1,fold_width=40', "a\n\n```t\nx\n```\n\nb\n");
    like($out, qr/\Aa\n\n$box\n```t\nx\n```\n\nb\n\z/, 'an error in a box');
    is((grep { length > 40 } split /\n/, $out), 0, '... in the width');
    like($show->('fold=1,fold_width=40', "- a\n\n  ```t\n  x\n  ```\n"), qr/^  \S+ t \S+ ?\n  \S+ Error: <b>/m, 'indented');
    like($show->('fold=1,fold_width=40,intact=image', "```t\nx\n```\n"), qr/ t .*\x1D.*Error: <b>.*\x1D.*# c.*\x1D/, 'kept in a pane');
    like($show->('colorize=0', "```t\nx\n```\n"), qr/^~~~ t error\nError: <b>\n# c\n~~~\n/m, 'without colorize');
    # the paragraph below is still folded, and the one above
    my $words = join("\n", ('word word word') x 6) . "\n";
    is((grep { length > 40 } split /\n/, $show->('fold=1,fold_width=40,refill=1', "$words\n```t\nx\n```\n\n$words")), 0,
       'with refill') if eval { require Markdown::Perl } or eval { require CommonMark };
    unlike($show->('fold=1', "~~~ \e[262mx error\ny\n~~~\n"), qr/ x \S+\n\S+ y/, 'not by a mark in the file');
}

# messages of a command which does not fail: each line once, in Japanese
{
    local $ENV{MDEE_EXPAND} = encode_utf8("t=echo 警告 >&2; echo OK #\036");
    open my $fh, '>', "$dir/w.md" or die; print $fh "```t\n```\n\n```t\n```\n"; close $fh;
    local $ENV{PERL5LIB} = join ":", "lib", $ENV{PERL5LIB} // ();
    my $greple = "greple -Mmd --begin '&expand' -- --filter $dir/w.md";
    is(scalar `$greple 2>&1 >/dev/null`, "警告\n", 'messages told once');
}

# the parts of a language
{
    my $front = "---\nlang: ja\n---\n";
    my $both = "::: ja\nあ\n:::\n::: en\nb\n:::\n";
    my $t = sub { expand($_[0], {}) };
    is($t->($front . "a\n\n$both"), $front . "a\n\nあ\n", 'the part of the language of the document');
    is($t->($both), $both, 'as it is without lang');
    is($t->("---\ntitle: x\n---\n$both"), "---\ntitle: x\n---\n$both", 'front matter without lang');
    is($t->("---\nlang: \"en-US\" # x\n---\n$both"), "---\nlang: \"en-US\" # x\n---\nb\n", 'with a region');
    is($t->("---\nlang: pt-BR\n---\n::: pt-PT\na\n:::\n::: pt-BR\nb\n:::\n::: pt\nc\n:::\n"),
        "---\nlang: pt-BR\n---\nb\nc\n", 'another region');
    for ("::: note\na\n:::\n", "```\n$both```\n", "<!--\n$both-->\n", "::: en\na\n", "::: en\n::: note\na\n:::\n:::\n") {
        is($t->($front . $_), $front . $_, 'left as it is: ' . s/\n/ /gr);
    }
    is($t->($front . "::: en\n```\n:::\n```\n:::\nc\n"), $front . "c\n", 'a code block in a part');
    is(expand($front . "::: ja\n```up\nb\n```\n:::\n", \%up), $front . "\nB\n", 'a block in a part');
    is($t->($front . "::: ja\n| あ | い |\n:::\n::: en\n| a | b |\n:::\n|--|--|\n"), $front . "| あ | い |\n|--|--|\n", 'the header of a table');
}

# the commands used when they are found, by stubs of them
sub stub {
    my($path, $script) = @_;
    open my $fh, '>', $path or die; print $fh "#!/bin/sh\n$script"; close $fh; chmod 0755, $path;
}
# in a process of its own: a command is looked for once
# with only a few commands of the system: pandoc and docker may be in /usr/bin
my $system = tempdir(CLEANUP => 1);
for my $name (qw(sh cat sleep)) {
    my($path) = grep { -x } map { "$_/$name" } qw(/bin /usr/bin) or die "$name: not found";
    symlink $path, "$system/$name" or die "$name: $!";
}
sub alone {
    my($path, $text, $file) = @_;
    local $ENV{PATH} = "$path:$system";
    local $ENV{MDEE_EXPAND} = $_[3] // '';
    open my $fh, '>', $file or die; print $fh $text; close $fh;
    open my $p, '-|', $^X, (map { "-I$_" } 'lib', @INC), '-CSD', '-MApp::Greple::md', '-MApp::Greple::md::expand', '-e',
        'local $/; open F, "<", $ARGV[0]; $_ = <F>; App::Greple::md::expand::expand(App::Greple::Common::FILELABEL() => $ARGV[0]); print', $file or die;
    local $/; my $out = <$p>; close $p; $out =~ s/\e\[262m//gr;
}
# what alone writes to the standard error, and its output
sub alone_err {
    open my $save, '>&', \*STDERR or die;
    my $tmp = File::Temp->new;
    open STDERR, '>', $tmp->filename or die;
    my $out = alone(@_);
    open STDERR, '>&', $save or die;
    open my $fh, '<', $tmp->filename or die;
    local $/; (scalar(<$fh>) // '', $out);
}
{
    my $embedz = "```embedz\nx\n```\n";
    my $plot = "```{.matplotlib preamble=pre.py caption=\"C\"}\nplt.plot()\n```\n";
    my $doc = tempdir(CLEANUP => 1); mkdir "$doc/sub";
    open my $fh, '>', "$doc/pre.py" or die; close $fh;
    my $file = "$doc/sub/a.md";
    my($none, $old, $new) = map { tempdir(CLEANUP => 1) } 1..3;
    stub("$none/docker", "exit 0\n");
    stub("$none/pandoc-embedz", "echo '  --standalone'\n");
    stub("$none/pandoc", "echo PANDOC >&2; exit 1\n");
    my $as_is = "; the embedz blocks are shown as they are\n";
    my $too_old = "pandoc-embedz is too old, without embedz-preview$as_is";
    my $pull = "no image to draw graphs; to get it: docker pull tecolicom/texlive-pandoc-ja\n";
    is_deeply([ alone_err($none, $embedz . $plot, $file) ],
              [ "mdee: ${too_old}mdee: $pull", "~~~ embedz error\n$too_old~~~\n\n$embedz\n~~~ matplotlib error\n$pull~~~\n\n$plot" ],
              'without embedz-preview, and without the image with how to get it');
    unlink "$none/docker";
    {
        my $bare = tempdir(CLEANUP => 1);
        my $no = "pandoc-embedz is not installed$as_is";
        is_deeply([ alone_err($bare, "a\n\n$embedz\nb\n\n$embedz", $file) ],
                  [ "mdee: $no", "a\n\n~~~ embedz error\n$no~~~\n\n$embedz\nb\n\n$embedz" ], 'no pandoc-embedz: told once');
        my $example = "````markdown\n$embedz````\n";
        is_deeply([ alone_err($bare, $example, $file) ], [ '', $example ], '... not for an example in a code block');
        stub("$bare/pandoc-embedz", "echo embedz-preview\n");
        is((alone_err($bare, $embedz, $file))[0], "mdee: pandoc is not installed$as_is", 'no pandoc');
    }
    is_deeply([ alone_err($none, $plot, $file) ], [ '', $plot ], 'as they are without docker, and nothing is told');
    stub("$none/docker", "exit 1\n");
    my $why = "docker is not running or does not answer; no graph is drawn\n";
    my $down = "mdee: $why";
    my $shown = "~~~ matplotlib error\n$why~~~\n\n$plot";
    is_deeply([ alone_err($none, "$plot\n$plot", $file) ], [ $down, "$shown\n$shown" ],
              'docker not running: told with each block, and once on the standard error');

    # pandoc, which gives the results of @_: [ position, status, text, a block around ]
    stub("$new/pandoc-embedz", "echo '-M embedz-preview=true'\n");
    my $pandoc = sub {
        my @block = map {
            my($pos, $status, $text, $around) = @$_;
            my $div = { t => 'Div', c => [ [ '', [ 'embedz' ], [ [ 'data-pos', $pos ], [ 'data-status', $status ] ] ],
                                           [ { t => 'RawBlock', c => [ 'markdown', $text ] } ] ] };
            $around ? { t => $around, c => [ [ $div ] ] } : $div;
        } @_;
        open my $fh, '>', "$doc/json" or die; print $fh JSON::PP->new->ascii->encode({ blocks => \@block }); close $fh;
        stub("$new/pandoc", qq{echo "\$@" > $doc/args; pwd > $doc/pwd; cat > $doc/in; cat $doc/json\n});
    };
    my $read = sub { open my $f, '<', "$doc/$_[0]" or return ''; local $/; <$f> };
    require JSON::PP;
    $pandoc->([ '1:1-4:1', 'ok', "\n\nあ\e]0;T\a\e[2J\n\n" ]);
    is(alone($new, $embedz, $file), "あ\n", 'embedz, without control sequences');
    is($read->('args'), "-f commonmark_x+sourcepos -t json --filter $new/pandoc-embedz -M embedz-preview=true\n",
        'the filter by its path, not one in the directory of the document');
    like($read->('pwd'), qr{/sub\n\z}, 'in the directory of the document');
    is($read->('in'), $embedz, 'the document');
    $pandoc->([ '2:1-5:1', 'ok', 'A' ], [ '5:1-8:1', 'ok', '' ], [ '9:1-12:1', 'error', "Error: b\nc\n" ]);
    is(alone($new, "a\n$embedz${embedz}b\n${embedz}c\n", $file),
        "a\n\nA\n\n<!-- embedz -->\n\nb\n\n~~~ embedz error\nError: b\nc\n~~~\n\n$embedz\nc\n",
        'several: a text, no output and an error');
    $pandoc->([ '1:3-2:1;2:3-3:1;3:3-4:1', 'ok', "- x\n\n  y\n", 'BulletList' ],
              [ '6:3-7:1;7:3-8:1;8:3-9:1', 'ok', "| a |\n", 'BlockQuote' ],
              [ '9:3-10:1;10:3-11:1;11:3-12:1', 'error', "e\n", 'BlockQuote' ]);
    is(alone($new, "- ```embedz\n  x\n  ```\n  z\n\n> ```embedz\n> x\n> ```\n> ```embedz\n> x\n> ```\n", $file),
        "- - x\n\n    y\n\n  z\n\n> | a |\n>\n> ```embedz\n> x\n> ```\n>\n> ~~~ embedz error\n> e\n> ~~~\n", 'in a list and quotes');
    $pandoc->([ '1:1-9:1', 'ok', 'A' ], [ '2:1-3:1', 'ok', 'B' ]);
    is(alone($new, $embedz, $file), $embedz, 'positions which are not of a block');
    $pandoc->([ '1:1-4:1', 'ok', $plot ]);
    is(alone($new, $embedz, $file, "matplotlib=echo PLOT #\036"), "PLOT\n", 'a graph made by embedz');
    stub("$new/pandoc", "echo RUN > $doc/args; echo 'Error: no file' >&2; exit 83\n");
    is(alone($new, $embedz, $file), "~~~ embedz error\nError: no file\n~~~\n\n$embedz", 'pandoc fails');
    unlink "$doc/args";
    is(alone($new, "embedz\n", $file) . $read->('args'), "embedz\n", 'not run without a block');
    is(alone($new, $embedz, $file, "embedz=\036"), $embedz, 'turned off');
    is(alone($new, $embedz, $file, "embedz=echo MINE #\036"), "MINE\n", 'a command of the user');

    {
        my $slow = tempdir(CLEANUP => 1);
        stub("$slow/docker", "echo tecolicom/texlive-pandoc-ja:v9.2; exec sleep 30\n");
        my $start = time;
        is_deeply([ alone_err($slow, $plot, $file) ], [ $down, $shown ], 'docker which does not answer');
        cmp_ok(time - $start, '<', 15, '... is not waited for');
    }

    local $ENV{TMPDIR} = tempdir(CLEANUP => 1);
    my $cache = "$ENV{TMPDIR}/mdee-plot-$<";
    stub("$new/docker", <<"END");
[ "\$1" = image ] && { echo tecolicom/texlive-pandoc-ja:latest; echo tecolicom/texlive-pandoc-ja:v9.2; echo tecolicom/texlive-pandoc-ja:v9.1; exit; }
echo "\$@" > "$doc/args"; for a; do last=\$a; done
cat "$cache/\${last#/plots/}" > "$doc/in"
echo '![C](/plots/g.png){#fig:x}'
END
    is(alone($new, $plot, $file), "![C]($cache/g.png){#fig:x}\n", 'a graph');
    my $args = $read->('args');
    like($args, qr/--network none /, 'no network');
    like($args, qr{:/work:ro }, 'the document is read-only');
    like($args, qr{ tecolicom/texlive-pandoc-ja:v9\.2 60 pandoc }, 'the newest image with a version');
    like($read->('in'), qr{^~~~\{\.matplotlib preamble=\.\./pre\.py caption="C"\}\nplt\.plot\(\)\n}, 'the preamble in the directory above');
    is_deeply([ glob "$cache/*" ], [], 'nothing left');

    stub("$new/docker", "[ \"\$1\" = image ] && { echo tecolicom/texlive-pandoc-ja:v9.2; exit; }\nexit 124\n");
    like(alone($new, $plot, $file), qr/\A~~~ matplotlib error\nError: stopped after \d+ seconds\n~~~\n\n\Q$plot\E\z/, 'stopped');
    stub("$new/docker", "[ \"\$1\" = image ] && { echo tecolicom/texlive-pandoc-ja:v9.2; exit; }\necho 'NameError: x' >&2\n");
    like(alone($new, $plot, $file), qr/~~~ matplotlib error\nNameError: x\n~~~/, 'no graph');
    is(App::Greple::md::Plot::script_error(<<'END'), "plt.plto([1])\nNameError: name 'x'\n", 'what python says');
[pandoc-plot] ERROR | Running command
[pandoc-plot] ERROR |     python3  "/tmp/pandocplot1.py"
[pandoc-plot] ERROR | ended with exit code ExitFailure 1
[pandoc-plot] ERROR | *******
[pandoc-plot] ERROR | Traceback (most recent call last):
[pandoc-plot] ERROR |   File "/tmp/pandocplot1.py", line 3, in <module>
[pandoc-plot] ERROR |     plt.plto([1])
[pandoc-plot] ERROR |     ^^^
[pandoc-plot] ERROR |   File "/usr/lib/x.py", line 9, in f
[pandoc-plot] ERROR |     y
[pandoc-plot] ERROR | NameError: name 'x'
[pandoc-plot] ERROR | 
[pandoc-plot] ERROR | *******
[pandoc-plot] ERROR | Command "python3" failed
END
}

# the image: [ plot_image, the images docker lists, the one used ]
{
    my $bin = tempdir(CLEANUP => 1);
    my $ja = 'tecolicom/texlive-pandoc-ja';
    for (
        [ '',            "$ja:latest $ja:v1.9 $ja:v1.8", "$ja:v1.9",     'the newest with a version' ],
        [ '',            "$ja:<none> $ja:latest",        "$ja:latest",   'latest' ],
        [ '',            "$ja:latest-arm64",             undef,          'nothing else' ],
        [ 'me/plot',     'me/plot:latest me/plot:3.1',   'me/plot:3.1',  'a name' ],
        [ 'me/plot:x',   'me/plot:x',                    'me/plot:x',    'a name with a tag' ],
        [ 'h:5000/plot', 'h:5000/plot:latest',           'h:5000/plot:latest', 'a port is not a tag' ],
        [ 'me/plot:x',   '',                             undef,          'a tag not found' ],
    ) {
        my($name, $list, $use, $label) = @$_;
        stub("$bin/docker", "echo \"\$@\" > $bin/args; printf '%s\\n' " . join(' ', map { "'$_'" } split ' ', $list) . "\n");
        local $ENV{PATH} = "$bin:/usr/bin:/bin";
        open my $p, '-|', $^X, (map { "-I$_" } 'lib', @INC), '-MApp::Greple::md::Plot', '-e',
            '$App::Greple::md::Plot::IMAGE = shift; print App::Greple::md::Plot::image() // App::Greple::md::Plot::trouble()', $name or die;
        is(scalar(<$p>), $use // "no image to draw graphs; to get it: docker pull " . ($name || $ja) . "\n", "image: $label");
        close $p;
        open my $fh, '<', "$bin/args" or die;
        like(scalar(<$fh>), qr/ \Q${\($name || $ja)}\E$/, '... asked by its name');
    }
}

# plot_local: without docker, the commands by their paths
{
    my $doc = tempdir(CLEANUP => 1); my $bin = tempdir(CLEANUP => 1);
    local $ENV{TMPDIR} = tempdir(CLEANUP => 1) . "/it's";
    mkdir $ENV{TMPDIR} or die;
    my $cache = "$ENV{TMPDIR}/mdee-plot-$<";
    my $plot = "```{.matplotlib caption=\"C\"}\nplt.plot()\n```\n";
    open my $fh, '>', "$doc/a.md" or die; print $fh $plot; close $fh;
    stub("$bin/docker", "touch $doc/DOCKER\n");
    my $local = sub {
        local $ENV{PATH} = "$bin:$system";
        local $ENV{GETOPTEX_NO_USER_SETTINGS} = 1;
        open my $p, '-|', $^X, (map { "-I$_" } 'lib', @INC), '-MApp::Greple::md', '-MApp::Greple::md::expand', '-e',
            '$App::Greple::md::Plot::LOCAL = 1; open STDERR, ">&", *STDOUT; $| = 1; local $/; open F, "<", $ARGV[0]; $_ = <F>;
             App::Greple::md::expand::expand(App::Greple::Common::FILELABEL() => $ARGV[0]); print', "$doc/a.md" or die;
        local $/; my $out = <$p>; close $p; $out =~ s/\e\[262m//gr;
    };
    stub("$bin/pandoc", "for a; do case \$a in plot-configuration=*) cat \"\${a#*=}\" > $doc/conf ;; esac; done\n"
         . "pwd > $doc/pwd; echo \"![C]($cache/g.png){#fig:x}\"\n");
    my $why = "plot_local: timeout pandoc-plot not found; no graph is drawn\n";
    is($local->(), "mdee: $why~~~ matplotlib error\n$why~~~\n\n$plot", 'plot_local: commands not found');
    stub("$bin/timeout", "echo \"\$@\" > $doc/args; shift; exec \"\$@\"\n");
    stub("$bin/pandoc-plot", "cat\n");
    is($local->(), "![C]($cache/g.png){#fig:x}\n", 'plot_local: a graph');
    my %got = map { open my $f, '<', "$doc/$_" or die "$_: $!"; local $/; ($_ => scalar <$f>) } qw(args conf pwd);
    like($got{args}, qr{^60 \Q$bin\E/pandoc .* --filter \Q$bin\E/pandoc-plot }, '... by their paths');
    is($got{conf}, "directory: '" . $cache =~ s/'/''/gr . "'\n", '... the directory of the graphs');
    is((split m{/}, $got{pwd} =~ s/\n//r)[-1], (split m{/}, $doc)[-1], '... run in the directory of the document');
    ok(! -e "$doc/DOCKER", '... docker is not used');
}

# with pandoc and pandoc-embedz themselves
SKIP: {
    skip 'no pandoc or pandoc-embedz with embedz-preview', 3
        if not do { no warnings 'once'; App::Greple::md::expand::ready($App::Greple::md::expand::DEFAULT{embedz}) };
    my $doc = tempdir(CLEANUP => 1);
    my $write = sub { my $f = "$doc/$_[0]"; open my $fh, '>', $f or die; print $fh $_[1]; close $fh; $f };
    $write->('pre.md', "```{.embedz define=t}\n::: ja\n{{ data | length }}件\n:::\n::: en\n{{ data | length }}\n:::\n```\n");
    $write->('pandoc-embedz', "#!/bin/sh\ntouch $doc/RUN\ncat\n");
    chmod 0755, "$doc/pandoc-embedz";
    my $front = "---\nlang: ja\nembedz:\n  require: pre.md\n---\n";
    my $use = "```{.embedz as=t format=lines}\n1\n2\n```\n";
    my $bad = "```{.embedz format=json}\n---\n---\n{{ cycler.__init__.__globals__.os.system('touch $doc/RUN') }}\n---\n[1]\n```\n";
    # a form feed and U+2028 are not ends of lines
    my $file = $write->('a.md', $front . "a\f\nb\x{2028}c\n\n$bad\n$use\n- d\n\n" . $use =~ s/^/  /mgr);
    my $out = do { local $_ = do { open my $fh, '<', $file or die; local $/; <$fh> };
        App::Greple::md::expand::expand(App::Greple::Common::FILELABEL() => $file); $_ };
    like($out, qr/~~~ embedz error\n.*unsafe.*\n~~~\n\n\Q$bad\E/, 'embedz: an error');
    like($out, qr/\n\n2件\n\n- d\n\n  2件\n\z/, 'embedz: a template, and in a list');
    ok(! -e "$doc/RUN", 'embedz: nothing in the document is run');
}

# --expand of mdee
{
    my $conf = tempdir(CLEANUP => 1);
    mkdir "$conf/mdee";
    local $ENV{XDG_CONFIG_HOME} = $conf;
    local $ENV{GETOPTEX_NO_USER_SETTINGS} = 'mdee';
    local $ENV{TERM_LUMINANCE} = 100;
    my $config = sub { open my $fh, '>', "$conf/mdee/config.sh" or die; print $fh @_; close $fh };
    my $mdee = sub { scalar `./script/mdee @_ $dir/t.md 2>&1` };
    my $command = "expand_command[t]='echo EXPANDED #'\n";
    unlike($mdee->('-s cat'), qr/EXPANDED|error/, 'mdee: no command');
    $config->($command);
    like($mdee->('-s cat'), qr/EXPANDED/, 'mdee: the default');
    like($mdee->('-s cat --no-theme'), qr/EXPANDED/, 'mdee: without themes');
    unlike($mdee->('-s cat --no-expand'), qr/EXPANDED/, 'mdee: --no-expand');
    unlike($mdee->('-f'), qr/EXPANDED/, 'mdee: not in a filter');
    like($mdee->('-f --expand'), qr/EXPANDED/, 'mdee: --expand');
    $config->($command, "default[expand]=\n");
    unlike($mdee->('-s cat'), qr/EXPANDED/, 'mdee: default[expand]');
}

done_testing;
