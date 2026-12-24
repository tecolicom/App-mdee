use strict;
use warnings;
use utf8;
use Test::More;
use open qw(:std :encoding(utf-8));

use File::Temp qw(tempdir);

use lib '.';
use t::Util;

# keep.heading-with=N: a heading tells ansicolumn how many lines it needs in
# the pane, so that it is not left at the bottom: itself, the empty
# lines after it, and N lines of text, or what is kept in one pane.

$ENV{HOME} = my $dir = tempdir(CLEANUP => 1);

my $PH = "\x{10EEEE}";

# a PNG which says it is W x H: only its header is read
sub png {
    my($file, $w, $h) = @_;
    open my $fh, '>:raw', $file or die;
    print $fh "\x89PNG\r\n\x1a\n", pack('N', 13), 'IHDR',
	pack('NNCCCCC', $w, $h, 8, 6, 0, 0, 0), "\0\0\0\0",
	pack('N', 0), 'IEND', "\xae\x42\x60\x82";
    close $fh;
}
png("$dir/a.png", 64, 68);	# 2 rows in 16x34 cells
png("$dir/mid.png", 320, 408);	# 12 rows
png("$dir/low.png", 64, 204);	# 6 rows
png("$dir/tall.png", 320, 680);	# 20 rows, all that the terminal has for an image

sub out {
    my($text, $cfg) = @_;
    open my $fh, '>:encoding(utf-8)', "$dir/x.md" or die;
    print $fh $text;
    close $fh;
    run("'-Mmd::config(mode=light,keep.heading-with=2,$cfg)' $dir/x.md")->stdout;
}

# the number of lines that each heading needs
sub needs {
    my($text, $cfg) = (@_, 'table=1');
    [ map { /^\e\]2674;need=(\d+)\e\\.*#/ ? $1 : () } split /\n/, out($text, $cfg) ];
}

my $img = "intact=table:image,image_types=png,image_term=80x24:16x34,image_tty=$dir/tty";

my @case = (
    'text'                 => "# A\n\na\nb\nc\n"                     => [ 4 ],
    'no empty line'        => "# A\na\nb\nc\n"                       => [ 3 ],
    'two empty lines'      => "# A\n\n\na\nb\n"                      => [ 5 ],
    'a paragraph of one line' => "# A\n\na\n\nb\n"                   => [ 3 ],
    'headings in a row'    => "# A\n\n## B\n\n### C\n\na\nb\n"       => [ 8, 6, 4 ],
    'headings without an empty line' => "# A\n## B\na\nb\n"          => [ 4, 3 ],
    'nothing after it'     => "a\n\n# A\n"                           => [ ],
    'code block'           => "# A\n\n```\n# not a heading\nb\n```\n" => [ 4 ],
    'list'                 => "# A\n\n- a\n- b\n- c\n"               => [ 4 ],
    'table as lines'       => "# A\n\n| a |\n|---|\n| b |\n| c |\n"  => [ 4 ],
);
while (my($name, $text, $need) = splice @case, 0, 3) {
    is_deeply(needs($text), $need, $name);
}

is_deeply(needs("# A\n\n| a |\n|---|\n| b |\n| c |\n", "table=1,intact=table"), [ 5 ],
	  'table: the header, the rule and the first row');
is_deeply(needs("# A\n\n| a |\n|---|\n| b |\n| c |\n", "table=1,intact=table,keep.table=all"), [ 6 ],
	  'table kept in one pane');

# an image: its line and its rows
is_deeply(needs("# A\n\n![a](a.png)\n\na\n", $img), [ 5 ], 'image');
is_deeply(needs("# A\n![a](a.png)\n\na\n", $img), [ 4 ], 'image right after the heading');
is_deeply(needs("# A\n\n<p align=\"center\">\n<img src=\"a.png\">\n</p>\n", $img), [ 6 ], 'image in <p>');
is_deeply(needs("# A\n\n<p align=\"center\">\n<img src=\"a.png\">\n</p>\n", "$img,keep.heading-with=1"), [ 6 ],
	  'image in <p>, heading-with=1: the line of the tag is not counted');
is_deeply(needs("# A\n\n<p>\n</p>\n\na\n", "$img,keep.heading-with=1"), [ 4 ], 'tags only');
is_deeply(needs("# A\n\n![a](none.png)\n\na\n", $img), [ 3 ], 'image which is not shown');

# not more than the lines of the text
is_deeply(needs("# A\n\na\nb\nc\n\nd\n", 'keep.heading-with=1'), [ 3 ], 'heading-with=1');
is_deeply(needs("# A\n\na\nb\nc\n\nd\n", 'keep.heading-with=3'), [ 5 ], 'heading-with=3');
is_deeply(needs("# A\n\na\nb\nc\n\nd\n", 'keep.heading-with=9'), [ 5 ], 'heading-with=9, for a text of 3 lines');

# A tall image takes the terminal height but four lines, which fill a
# pane with the line of the image.  After headings it is as much lower,
# so that all of them are in one pane.
{
    my $rows = sub { scalar grep { /$PH/ } split /[\n\x1D]/, out(@_) };
    is($rows->("a\n\n![a](tall.png)\n", $img), 20, 'tall image');
    is($rows->("# A\n\n![a](tall.png)\n", $img), 18, 'tall image after a heading and an empty line');
    is_deeply(needs("# A\n\n![a](tall.png)\n", $img), [ 21 ], 'all fit in a pane');
    is($rows->("# A\n![a](tall.png)\n", $img), 19, 'tall image right after a heading');
    is($rows->("# A\n\n## B\n\n![a](tall.png)\n", $img), 16, 'tall image after two headings');
    is_deeply(needs("# A\n\n## B\n\n![a](tall.png)\n", $img), [ 21, 19 ], 'all fit in a pane');
    is($rows->("# A\n\n<p>\n<img src=\"tall.png\">\n</p>\n", $img), 17, 'tall image in <p>');
    is_deeply(needs("# A\n\n<p>\n<img src=\"tall.png\">\n</p>\n", "$img,keep.heading-with=$_"), [ 21 ], "tall image in <p>, heading-with=$_: all fit in a pane")
	for 1, 2, 5;
    is($rows->("# A\n\ntext\n\n![a](tall.png)\n", $img), 20, 'tall image after text');
    is($rows->("# A\n\n![a](tall.png)\n", "$img,keep.heading-with=0"), 20, 'tall image without keep.heading-with');
    is($rows->("# A\n\n![a](tall.png)\n", "$img,image_rows=10"), 10, 'lower by image_rows');

    # a pane lower than the terminal (rows of nup): 11 lines are 2 of
    # the border, the line of the image, and 8 rows
    # (only the header of the files is real: they cannot be made less than half)
    is($rows->("a\n\n![a](mid.png)\n", "$img,pane_height=11"), 8, 'pane_height: tall image');
    is($rows->("# A\n\n![a](mid.png)\n", "$img,pane_height=11"), 6, 'pane_height: after a heading');
    is_deeply(needs("# A\n\n![a](mid.png)\n", "$img,pane_height=11"), [ 9 ], 'pane_height: all fit in a pane');
    is($rows->("a\n\n![a](low.png)\n", "$img,pane_height=11,image_rows=5"), 5, 'pane_height: lower by image_rows');
    is($rows->("a\n\n![a](a.png)\n", "$img,pane_height=11"), 2, 'pane_height: small image');
    is($rows->("# A\n\n## B\n\n![a](low.png)\n", "$img,pane_height=6"), 3, 'pane_height: no room below the headings');
    is($rows->("a\n\n![a](a.png)\n", "$img,pane_height=3"), 1, 'pane_height: no room at all');
    is($rows->("a\n\n![" . "a" x 50 . "](mid.png)\n", "$img,pane_height=11,fold=1,fold_width=40"), 7,
       'pane_height: the line of the image is folded in two');
    is($rows->("a\n\n![" . "a" x 50 . "](mid.png)\n", "$img,pane_height=11,fold=1,fold_width=40,image_source=0"), 8,
       'pane_height: a long line which is not shown');
}

# off, and the same text
{
    my $text = "# A\n\n## `B`\n\na\nb\n\n- c\n";
    for my $hm (0, 1) {
	my $off = out($text, "heading_markup=$hm,keep.heading-with=0");
	unlike($off, qr/2674/, "heading_markup=$hm, keep.heading-with=0: no sequence");
	my $on = out($text, "heading_markup=$hm");
	like($on, qr/^\e\]2674;need=6\e\\/, "heading_markup=$hm: at the start of the line");
	is($on =~ s/\e\]2674;[^\e]*\e\\//gr, $off, "heading_markup=$hm: the rest is the same");
    }
}

done_testing;
