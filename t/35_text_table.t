use strict;
use warnings;
use utf8;
use Test::More;
use open qw(:std :encoding(utf-8));
use File::Temp qw(tempfile);

use lib '.';
use t::Util;
use App::Greple::md;

# The simple, multiline and grid tables of pandoc are shown as they are
# written: not joined, not folded, and with their marks, for a column out
# of line to be seen.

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
    my %l = App::Greple::md::text_tables($_[0]);
    my @r;
    for my $n (sort { $a <=> $b } keys %l) {
	if (@r and $r[-1][1] == $n - 1) { $r[-1][1] = $n } else { push @r, [ $n, $n ] }
    }
    join ' ', map { "$_->[0]-$_->[1]" } @r;
}

for (@table) {
    my($name, $text) = @$_;
    my $n = $text =~ tr/\n//;
    is(found("para\n\n$text\nafter\nmore\n"), '3-' . ($n + 2), "$name: found");
    is(found("para\n\n$text" =~ s/\n/\r\n/gr), '3-' . ($n + 2), "$name: found in a CRLF file");
}
is(found("$simple\n$no_header\n$grid"), '1-4 6-9 11-16', 'one after another');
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
    my $out = run("'-Mmd::config($config)' --cm code_tick= --cm emphasis_mark='sub{\"\"}' -- $file")->stdout;
    $out =~ s/\e\[[\d;]*[mK]//g;
    $out;
}

my $all  = join "\n", map { $_->[1] } @table;
my $long = "word word word word word word word\nword word word\n";
my $fold = "fold=1,fold_width=20,table_width=20,omit=escape";
for my $c ("$fold,refill=1", $fold, "$fold,refill=1,table=0") {
    is(show($c, "$all"), $all, "as written: $c");
}
my $pipe = "| a | b |\n|---|---|\n| 1 | 2 |\n";
my $out = show("$fold,refill=1,rule=0,intact=table", "$long\n$pipe\n$simple\n$long\n$multiline\n: cap\n");
is($out =~ tr/\n//, 3 + 1 + 1 + 1 + 1 + 1 + 3 + 1 + 1 + 1 + 1, 'intact=table: a line for each table')
    or diag $out;
my %group = map { $_ => [ show("intact=table,keep.table=$_", "$simple\n$multiline\n$grid") =~ /^([^\x1f\n]*)/mg ] } qw(none head all);
is_deeply([ map { tr/\x1d// } grep { length } @{$group{none}} ], [ 0, 0, 0 ], 'keep.table=none');
is_deeply([ map { tr/\x1d// } grep { length } @{$group{head}} ], [ 2, 4, 3 ], 'keep.table=head: to the first row');
is_deeply([ map { tr/\x1d// } grep { length } @{$group{all}} ],
	  [ map { tr/\n// - 1 } $simple, $multiline, $grid ], 'keep.table=all');
$out =~ tr/\x1d\x1f/\n\n/;
like($out, qr/\Q$_\E/, 'intact=table: the lines as written') for $simple, $multiline;
is(scalar(() = $out =~ /^word word word word$/mg), 4, 'the paragraphs are joined and folded') or diag $out;

done_testing;
