use strict;
use warnings;
use utf8;
use Test::More;
use open qw(:std :encoding(utf-8));
use File::Temp qw(tempfile);

use lib '.';
use t::Util;

# The attributes of pandoc after a heading or an image

sub show {
    my($text, $config, @cm) = @_;
    my($fh, $file) = tempfile(SUFFIX => '.md', UNLINK => 1);
    binmode $fh, ':encoding(utf-8)';
    print $fh $text;
    close $fh;
    my $out = run(join ' ', "'-Mmd::config($config)'", @cm, "-- $file")->stdout;
    $out =~ s/\e\[[\d;]*[mK]//g;
    $out =~ s/\e\]8;.*?\e\\//g;
    $out;
}
my $mark = q(--cm 'attribute=sub{"<$_>"}');

for ([ '# A b {#sec:x}'             => '# A b <{#sec:x}>',             '# A b' ],
     [ '### A {-}'                  => '### A <{-}>',                  '### A' ],
     [ '# A {.unnumbered .unlisted}' => '# A <{.unnumbered .unlisted}>', '# A' ],
     [ '# 長い {#sec:長い short="短い 題"}' => '# 長い <{#sec:長い short="短い 題"}>', '# 長い' ],
     [ '![x](y.png){width=80% #fig:x}' => '![x]<{width=80% #fig:x}>',   '![x]' ],
     [ 'see ![x](y.png){#a}, z'     => 'see ![x]<{#a}>, z',             'see ![x], z' ],
     [ '# A{#x}'                    => '# A<{#x}>',                    '# A' ],
     # not attributes
     (map { [ $_, $_, $_ ] } '# A {b}', '# A {b c}', '# A {#x} b', '# A {}', 'text {#x}', '![x] {#a}'),
     [ '![x](y.png) {#a}'           => '![x] {#a}',                     '![x] {#a}' ],
    ) {
    my($text, $color, $omit) = @$_;
    is(show("$text\n", 'colorize=1', $mark), "$color\n", "color: $text");
    is(show("$text\n", 'omit=attribute'), "$omit\n", "omit: $text");
}
is(show("### A {#x}\n", 'hashed.h3=1,omit=attribute'), "### A ###\n", 'closing hashes');
is(show("```\n# A {#x}\n```\n", 'omit=attribute'), "```\n# A {#x}\n```\n", 'not in code');

done_testing;
