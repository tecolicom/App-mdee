use strict;
use warnings;
use utf8;
use Test::More;
use open qw(:std :encoding(utf-8));

use File::Temp qw(tempdir);

use lib '.';
use t::Util;

# keep.item-with=N: a list item of one line tells ansicolumn how many
# lines it needs in the pane, to be with its description, which is
# indented after an empty line.

$ENV{HOME} = my $dir = tempdir(CLEANUP => 1);

sub out {
    my($text, $cfg) = @_;
    open my $fh, '>:encoding(utf-8)', "$dir/x.md" or die;
    print $fh $text;
    close $fh;
    run("'-Mmd::config(mode=light,$cfg)' $dir/x.md")->stdout;
}

sub needs {
    my($text, $cfg) = (@_, 'keep.item-with=1');
    [ map { /^\e\]2674;need=(\d+)\e\\/ ? $1 : () } split /\n/, out($text, $cfg) ];
}

my @case = (
    'item and description' => "- **--bs**\n\n    a\n    b\n"         => [ 3 ],
    'code span'            => "- `--bs`\n\n    a\n"                   => [ 3 ],
    'two empty lines'      => "- a\n\n\n  b\n"                        => [ 4 ],
    'numbered'             => "1. a\n\n   b\n"                        => [ 3 ],
    'nested'               => "- a\n\n    - b\n\n        c\n"         => [ 5, 3 ],
    'code block below'     => "- a\n\n    ```\n    x\n    ```\n"      => [ 3 ],
    'items only'           => "- a\n- b\n\n- c\n\ntext\n"             => [ ],
    'no empty line'        => "- a\n  b\n\n  c\n"                     => [ ],
    'definition'           => "term\n\n: a\n\n: b\n"                 => [ 3 ],
    'definition by ~'      => "x\n\nterm\n\n  ~ a\n"               => [ 3 ],
    'definition without an empty line' => "term\n: a\n"             => [ ],
    'paragraph of two lines' => "a\nb\n\n: c\n"                    => [ ],
    'code block before a colon' => "```\na\n```\n\n: b\n"          => [ ],
    'comment before a colon' => "<!-- a\nb -->\n\n: b\n"           => [ ],
    'in a code block'      => "```\n- a\n\n    b\n```\n"              => [ ],
);
while (my($name, $text, $need) = splice @case, 0, 3) {
    is_deeply(needs($text), $need, $name);
}

is_deeply(needs("- a\n\n  b\n  c\n  d\n", 'keep.item-with=2'), [ 4 ], 'item-with=2');
is_deeply(needs("# A\n\n- a\n\n  b\n", 'keep.item-with=1,keep.heading-with=1'), [ 5, 3 ],
	  'a heading needs the lines of the item, too');
is_deeply(needs("# A\n\n- a\n\n  b\n", 'keep.heading-with=1'), [ 3 ], 'heading-with only');

for my $keep ('keep.item-with=1', 'keep.item-with=1,keep.heading-with=1') {
    my $out = out("# A\n\n: b\n", $keep);
    is(() = $out =~ /2674/g, 1, "a heading before a colon: $keep");
    like($out, qr/^\e\]2674;need=3\e/, 'one sequence with the number');
}

# an item which is folded is folded as before
{
    my $text = "- " . "word " x 10 . "end\n\n    b\n\n- short\n\n    c\n";
    my $cfg = 'fold=1,fold_width=30';
    my $on = out($text, "$cfg,keep.item-with=1");
    is(() = $on =~ /2674/g, 1, 'only the item of one line is marked');
    is($on =~ s/\e\]2674;[^\e]*\e\\//gr, out($text, $cfg), 'the rest is the same');
}

unlike(out("- a\n\n  b\n", 'colorize=1'), qr/2674/, 'off by default');

done_testing;
