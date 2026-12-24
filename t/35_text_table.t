use strict;
use warnings;
use utf8;
use Test::More;
use open qw(:std :encoding(utf-8));
use File::Temp qw(tempfile);

use lib '.';
use t::Util;
use App::Greple::md;

# The simple and multiline tables of pandoc are formatted as the pipe
# tables are.  A grid table, and the others with table=0, are shown as they
# are written: not joined, not folded, and with their marks.

my $simple = <<'END';
  Right     Left     *Center*   Default
-------     ------ ----------   -------
     12     **12**     `12`          12
    123     123       12\*          123
END
my $no_header = <<'END';
------- ------
日本語  abc
漢字    def
------- ------
END
my $multiline = <<'END';
-------------------------------
 Centered   Default
  Header    Aligned
----------- -------------------
   First    Example of a row
            in two lines.

  Second    - another one
-------------------------------
END
my $multiline_no_header = <<'END';
----------- -------------------
   First    Example of a row
            in two lines.

  Second    another one
----------- -------------------
END
my $grid = <<'END';
+---------+-----------+
| Fruit   | Advantage |
+=========+===========+
| Bananas | - wrapper |
|         | - color   |
+---------+-----------+
END
my @table = (
    [ 'simple', $simple ], [ 'simple, no header', $no_header ],
    [ 'multiline', $multiline ], [ 'multiline, no header', $multiline_no_header ],
    [ 'grid', $grid ],
);

# the lines found, as ranges
sub found {
    join ' ', map { "$_->{first}-$_->{last}" } App::Greple::md::text_tables($_[0]);
}

for (@table) {
    my($name, $text) = @$_;
    my $n = $text =~ tr/\n//;
    is(found("para\n\n$text\nafter\nmore\n"), '3-' . ($n + 2), "$name: found");
    is(found("para\n\n$text" =~ s/\n/\r\n/gr), '3-' . ($n + 2), "$name: found in a CRLF file");
}
is(found("$simple\n$no_header\n$grid"), '1-4 6-9 11-16', 'one after another');
is(found("$multiline: cap\n"), '1-9', 'a caption right below');
for (
    [ 'a rule',                  "a\n\n---- ----\n\nb\n" ],
    [ 'no line to close it',     "a\n\n---- ----\nb\nc\n" ],
    [ 'a heading',               "text\n----\n\nb\n" ],
    [ 'a heading after a line of dashes', "---- ----\ntext\n\n# h\n\nx\n---- ----\n" ],
    [ 'a fenced code block',     "```\n$simple```\n" ],
    [ 'indented code',           $simple =~ s/^/    /mgr ],
    [ 'a border alone',          "+---+---+\n\ntext\n" ],
) {
    my($name, $text) = @$_;
    is(found($text), '', "$name: not a table");
}

sub show {
    my($config, $text) = @_;
    my($fh, $file) = tempfile(SUFFIX => '.md', UNLINK => 1);
    binmode $fh, ':encoding(utf-8)';
    print $fh $text;
    close $fh;
    my $out = run("'-Mmd::config(table_gap=1,$config)' --cm code_tick= --cm emphasis_mark='sub{\"\"}' -- $file")->stdout;
    $out =~ s/\e\[[\d;]*[mK]//g;
    $out;
}

my $all  = join "\n", map { $_->[1] } @table;
my $long = "word word word word word word word\nword word word\n";
my $fold = "fold=1,fold_width=20,table_width=20,omit=escape";
for my $c ("$fold,refill=1", $fold) {
    is(show("$c,table=0", $all), $all, "as written: $c,table=0");
    is(show($c, $grid), $grid, "grid: $c");
}
my $out = show("$fold,refill=1,intact=table", "$long\n$grid\n$long\n: cap\n");
is($out =~ tr/\n//, 3 + 1 + 1 + 1 + 3 + 1 + 1, 'grid, intact=table: one line');
$out =~ tr/\x1d\x1f/\n\n/;
like($out, qr/\Q$grid\E/, 'grid, intact=table: the lines as written');
is(scalar(() = $out =~ /^word word word word$/mg), 4, 'the paragraphs are joined and folded') or diag $out;
for ([ none => 0 ], [ head => 3 ], [ all => 5 ]) {
    my($keep, $n) = @$_;
    is(show("intact=table,keep.table=$keep", $grid) =~ tr/\x1d//, $n, "grid, keep.table=$keep");
}

# pandoc_table
is(join(' ', map { map { $_->{type} } App::Greple::md::text_tables($_->[1]) } @table),
   'simple simple multiline multiline grid', 'the types');
{
    my %is = map { $_->[0] => show('refill=1', $_->[1]) } @table;
    my %not = map { $_->[0] => show('refill=1,pandoc_table=none', $_->[1]) } @table;
    for (@table) {
        my $name = $_->[0];
        isnt($not{$name}, $is{$name}, "pandoc_table=none: $name is text");
        my($type) = $name =~ /^(\w+)/;
        is(show("refill=1,pandoc_table=$type", $_->[1]), $is{$name}, "pandoc_table=$type: $name");
        my $other = join ':', grep { $_ ne $type } qw(simple multiline grid);
        is(show("refill=1,pandoc_table=$other", $_->[1]), $not{$name}, "pandoc_table=$other: $name");
        is(show("refill=1,pandoc_table=0", $_->[1]), $not{$name}, "pandoc_table=0: $name");
        is(show("refill=1,pandoc_table=1", $_->[1]), $is{$name}, "pandoc_table=1: $name");
    }
}
like(show('refill=1,pandoc_table=none', "a\nb\n\n| x | y |\n|---|---|\n| 1 | 2 |\n"), qr/^a b\n.*\x{253c}/ms, 'pandoc_table=none: a pipe table is a table');
unlike(show('pandoc_table=pipe', "a\n"), qr/^a$/m, 'an unknown type is an error');

# The rows of a pipe table made of the others
sub rows {
    my($text) = @_;
    my($t) = App::Greple::md::text_tables($text);
    join "\n", App::Greple::md::aligned_rows($t->{rule} - $t->{first}, (split /\n/, $text)[$t->{first} - 1 .. $t->{last} - 1]);
}
is(rows($simple), <<'END' =~ s/\n\z//r, 'simple: the cells and the alignment');
| Right | Left | *Center* | Default |
|-:|-|-:|-|
| 12 | **12** | `12` | 12 |
| 123 | 123 | 12\* | 123 |
END
is(rows($simple =~ s/^/ /mgr), rows($simple), 'with an indent');
is(rows($no_header), "|-|-|\n| 日本語 | abc |\n| 漢字 | def |", 'no header');
is(rows($multiline), <<'END' =~ s/\n\z//r, 'multiline: the lines of a cell are joined');
| Centered Header | Default Aligned |
|:-:|-|
| First | Example of a row in two lines. |
| Second | - another one |
END
is(rows($multiline_no_header), <<'END' =~ s/\n\z//r, 'multiline without a header');
|:-:|-|
| First | Example of a row in two lines. |
| Second | another one |
END
is(rows("a    b\n---- ----\n漢字）x\nabc 漢字\nabcdefg x\n漢字漢字 x\n\n"),
   "| a | b |\n|-|-|\n| 漢字） | x |\n| abc 漢 | 字 |\n| abcde | fg x |\n| 漢字漢 | 字 x |", 'a text over a border is cut as by pandoc');
is(rows("a    b    c    d\n---- ---- ---- ----\n漢字）abc xyz  123\n漢字 漢字）xyz 123\n漢字）漢字 xyz  123\n\n"),
   "| a | b | c | d |\n|-|-|-|-|\n| 漢字） | abc | xyz | 123 |\n| 漢字 | 漢字） | xyz | 123 |\n| 漢字） | 漢字 | xyz | 123 |",
   'the columns after a character over a border are cut at their own places');
is(rows("abcd b\n---  ----\n漢字 x\n\n"), "| abcd | b |\n|-|-|\n| 漢字 | x |", 'a text wider than the dashes');
is(rows("a    b\n---- ----\nabcde f\n\n"), "| a | b |\n|-|-|\n| abcde | f |", 'a text to the border');
is(rows("----------\na    b\n---- -----\nx    あ\n     い\n\ny    c\\\n     d\n----------\n"),
   "| a | b |\n|-|-|\n| x | あい |\n| y | c\\\x{2028}d |", 'no space between wide characters, and a break');
is(rows("----------\na\\   b\\\n---- -----\nx    c\\\n     d\\\n\ny    e\\\\\n----------\n"),
   "| a\\ | b\\ |\n|-|-|\n| x | c\\\x{2028}d\\\x{2028}\x{a0} |\n| y | e\\\\ |",
   'a break at the end of a cell of a multiline table, not of the header');
is(rows("a    b\n---- -----\nx    c\\\n\n"), "| a | b |\n|-|-|\n| x | c\\ |", 'not in a simple table');
is(show('rule=0,omit=escape', "----------\na    b\n---- -----\nx    c\\\n\ny    d\n----------\n") =~ tr/\x{a0}/ /r =~ s/\h+$//mgr,
   " a| b\n--|--\n x| c\n  |\n y| d\n", 'an empty line below it');

is(show('refill=1,rule=0', "a\nb\n\n$multiline\nc\nd\n\n| x | y |\n|---|---|\n\ne\nf\n") =~ s/\h+$//mgr, <<'END', 'formatted, and the text below joined');
a b

 Centered Header| Default Aligned
----------------|-------------------------------
      First     | Example of a row in two lines.
     Second     | - another one

c d

 x| y
--|--

e f
END
is(show('rule=0', "a    b\n---- ----\nx|y  \\|\n\n") =~ s/\h+$//mgr, " a  | b\n----|---\n x|y| \\|\n\n", 'a pipe in a cell');
unlike(show("$fold,refill=1", "$long\n$multiline\n$long"), qr/^.{21,}$/m, 'in the width, with the text around');

done_testing;
