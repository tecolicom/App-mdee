use strict;
use warnings;
use utf8;
use Test::More;
use open qw(:std :encoding(utf-8));
use File::Temp qw(tempfile);

use lib '.';
use t::Util;
use t::Full;
use App::Greple::md;
use App::Greple::md::Blocks qw(available);

# What is a table is found once, by the rule of GFM (find_blocks): it is
# formatted wherever it is, in a list or a quote, or left as written with
# table=0, and never joined as the lines of a paragraph; other lines with
# pipes are text.  The same with and without refill, with every parser.

# all the texts in one file, each below a heading, for one run of greple
sub show {
    my($config, @text) = @_;
    my($fh, $file) = tempfile(SUFFIX => '.md', UNLINK => 1);
    print $fh map { "# T\n\n$_\n" } @text;
    close $fh;
    my $out = run("'-Mmd::config(table_gap=1,$config)' -- $file")->stdout;
    unlike($out, qr/\e\[25[6-9]m/, "$config: no mark is left");
    $out =~ s/\e\[[\d;]*[mK]//g;
    $out =~ tr/\x1d\x1f/\n\n/ if $config =~ /intact/;
    $out =~ s/\h+$//mg;
    my(undef, @out) = split /^# T\n\n/m, $out, -1;
    s/\n\z// for @out;
    @out;
}

# each case of [ name, text, expected ] by one run
sub check {
    my($config, $label, @case) = @_;
    my @out = show($config, map { $_->[1] } @case);
    is($out[$_], $case[$_][2], "$case[$_][0]: $label") for keys @case;
}

my @table = (
    [ 'plain', "| a | b |\n|---|---|\n| 1 | 2 |\n",
	       " a| b\n--|--\n 1| 2\n" ],
    [ 'in a list', "- x\n\n  | a | b |\n  |---|---|\n  | 1 | 2 |\n",
		   "- x\n\n   a| b\n  --|--\n   1| 2\n" ],
    [ 'deep in a list', "- x\n    - y\n\n      | a | b |\n      |---|---|\n      | 1 | 2 |\n",
			"- x\n    - y\n\n       a| b\n      --|--\n       1| 2\n" ],
    [ 'after a list marker', "- | a | b |\n  |---|---|\n  | 1 | 2 |\n- y\n",
			     "-  a| b\n  --|--\n   1| 2\n- y\n" ],
    [ 'after a number', "1. | a | b |\n   |---|---|\n   | 1 | 2 |\n",
			"1.  a| b\n   --|--\n    1| 2\n" ],
    [ 'rows indented each in its own way', "- x\n\n  | a | b |\n |---|---|\n   | 1 | 2 |\n    | 3 | 4 |\n",
					   "- x\n\n   a| b\n  --|--\n   1| 2\n   3| 4\n" ],
    [ 'after a list marker in a quote', "> - | a | b |\n>   |---|---|\n>   | 1 | 2 |\n",
					"> -  a| b\n>   --|--\n>    1| 2\n" ],
    [ 'in a quote', "> | a | b |\n> |---|---|\n> | 1 | 2 |\n",
		    ">  a| b\n> --|--\n>  1| 2\n" ],
    [ 'without the outer pipes', "a | b\n:-- | --:\n1 | 22\n",
				 " a|  b\n--|---\n 1| 22\n" ],
    [ 'header only', "| a | b |\n|---|---|\n", " a| b\n--|--\n" ],
    [ 'below text', "x\n| a | b |\n|---|---|\n| 1 | 2 |\n\ny\n",
		    "x\n a| b\n--|--\n 1| 2\n\ny\n" ],
    [ 'a caption of pandoc below', "| a | b |\n|---|---|\n| 1 | 2 |\n: cap\n",
				   " a| b\n--|--\n 1| 2\n: cap\n" ],
    [ 'the header in a container', "::: en\n| a | b |\n:::\n|---|---|\n| 1 | 2 |\n",
				   "::: en\n| a | b |\n:::\n--|--\n 1| 2\n" ],
    [ 'text right below is not a row', "| a | b |\n|---|---|\n| 1 | 2 |\nc\n",
				   " a| b\n--|--\n 1| 2\nc\n" ],
    [ 'CRLF', "a | b\r\n---|---\r\n1 | 2\r\n", " a| b\n--|--\n 1| 2\n" ],
    [ 'colors in the file', "\e[31m| a | b |\e[m\e[K\n|---|---|\n\e[32m| 1 | 2 |\e[m\n",
			    " a| b\n--|--\n 1| 2\n" ],
    [ 'an escaped pipe', "a \\| x | b\n---|---\n1 | 2\n",
			 " a \\| x| b\n-------|--\n 1     | 2\n" ],
);
my @text = (
    [ 'pipes in a paragraph', "a | b\nc | d\n", "a | b c | d\n" ],
    [ 'no delimiter row', "| a | b |\n| 1 | 2 |\n| 3 | 4 |\n", "| a | b | | 1 | 2 | | 3 | 4 |\n" ],
    [ 'other number of cells', "a | b | c\n---|---\n", "a | b | c ---|---\n" ],
);
my @code = (
    [ 'indented code', "x\n\n    | a | b |\n    |---|---|\n    | 1 | 2 |\n" ],
    [ 'fenced code', "```\n| a | b |\n|---|---|\n| 1 | 2 |\n```\n" ],
    [ 'fenced code in a list', "- x\n\n    ```\n    | a | b |\n    |---|---|\n    ```\n" ],
);

my @parsers = available();
my $as_is = sub { map { [ $_->[0], $_->[1], $_->[1] =~ s/\e\[[\d;]*[mK]//gr ] } @_ };
for my $parser ($FULL ? @parsers : $parsers[0]) {
    subtest $parser => sub {
	my $c = "refill_parser=$parser,rule=0";
	check("$c,refill=1", 'formatted', @table, @text, $as_is->(@code));
	check($c, 'formatted, no refill', @table, $as_is->(@text, @code));
	check("$c,table=0,refill=1", 'table=0', $as_is->(@table), @text, $as_is->(@code));
	check("$c,table=0", 'table=0, no refill', $as_is->(@table, @text, @code));
    } if $parser;
}

# without a parser, the lines between empty ones are paragraphs
is_deeply([ map { "$_->{first}-$_->{last}" } App::Greple::md::plain_blocks(
		"a | b\n---|---\n1 | 2\n\n    code\n\n```\n\nx\n```\ny\n") ],
	  [ qw(1-3 11-11) ], 'plain_blocks');

# table=0 with omit=escape: a pipe without its backslash would look like
# one between cells
my $esc = "| a\\|b | \\*c\\* |\n|---|---|\n";
is((show('table=0,omit=escape', $esc))[0], "| a\\|b | *c* |\n|---|---|\n", 'table=0, omit=escape');
is((show('rule=0,omit=escape', $esc))[0], " a|b| *c*\n----|----\n", 'omit=escape');

# the width of the prefix is taken from that of the table, also when
# the table is one line for ansicolumn (intact)
{
    my @prefix = ('', '> ', '      ');
    my @in = map {
	my $prefix = $_;
	($prefix =~ /^ / ? "- a\n    - b\n\n" : '')
	    . join '', map { "$prefix$_\n" } '| k | v |', '|---|---|', '| x | ' . 'word ' x 20 . '|';
    } @prefix;
    my $c = "fold=1,fold_width=40,table_width=40,refill=1";
    my @out = show($c, @in);
    my @intact = show("$c,intact=table", @in);
    for my $i (keys @prefix) {
	my $prefix = $prefix[$i];
	my @l = grep { /[\x{2502}\x{253c}]/ } split /\n/, $out[$i];
	cmp_ok(scalar(@l), '>', 3, "'$prefix': wrapped");
	is(scalar(grep { !/^\Q$prefix\E/ or length > 40 } @l), 0, "'$prefix': the prefix on each line, in the width");
	is($intact[$i], $out[$i], "'$prefix': intact=table has the same lines");
    }
}

done_testing;
