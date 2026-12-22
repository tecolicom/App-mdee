use strict;
use warnings;
use Test::More;
use open qw(:std :encoding(utf-8));
use File::Temp qw(tempfile);

use lib '.';
use t::Util;

# omit=escape: the backslashes of escapes and of hard line breaks are
# left out, and an escaped character is not a mark

sub show {
    my($text, $config, $color) = @_;
    my($fh, $file) = tempfile(SUFFIX => '.md', UNLINK => 1);
    print $fh $text;
    close $fh;
    my $out = run("'-Mmd::config($config)' -- $file")->stdout;
    $out =~ s/\e\[[\d;]*[mK]//g unless $color;
    $out =~ s/\e\]8;.*?\e\\//g;
    $out;
}
my $omit = 'omit=escape,tick_open=`,tick_close=`';

for ([ 'a \* b \* c, \_x\_, 1\. two' => 'a * b * c, _x_, 1. two' ],
     [ '\# not a heading'            => '# not a heading' ],
     [ '\`tick\`'                    => '`tick`' ],
     [ 'two \\\\ one, \a \9 stay'    => 'two \\ one, \a \9 stay' ],
     [ '`a\*b` and ``c\_`d``'        => '`a\*b` and `c\_`d`' ],
     [ "a `b\\*\nc\\*` d\\*"         => "a `b\\*\nc\\*` d*" ],
     [ '<a title="\*">\*</a>'        => '<a title="\*">*</a>' ],
     [ '$\{a\}$ and \$5 \* \$6'      => '$\{a\}$ and $5 * $6' ],
     [ "\$\$\n\\{ a \\\\\nb \\}\n\$\$" => "\$\$\n\\{ a \\\\\nb \\}\n\$\$" ],
     [ '[a\]b](x\_y)'                => '[a]b]' ],
     [ '![a\*b](x\_y)'               => '![a*b]' ],
     [ "```\n\\*\n```"               => "```\n\\*\n```" ],
     [ "text\n\n    a \\* \\\n    b" => "text\n\n    a \\* \\\n    b" ],
     [ "- a\n    - b\n\n      c \\*" => "- a\n    - b\n\n      c *" ],
     [ "- a\n\n    ```\n    \\*\n    ```\n\n    \\*" => "- a\n\n    ```\n    \\*\n    ```\n\n    *" ],
     [ "```\n    \\*\n```\n\\*"      => "```\n    \\*\n```\n*" ],
     [ "one\\\ntwo"                  => "one\ntwo" ],
     [ "> one\\\n> two"              => "> one\n> two" ],
     [ "one\\\\\ntwo"                => "one\\\ntwo" ],
     [ "last\\\n\nnext"              => "last\\\n\nnext" ],
     [ "last\\\n- item"              => "last\\\n- item" ],
     [ "# head\\\ntext"              => "# head\\\ntext" ],
     [ "one\\\r\ntwo"                => "one\r\ntwo" ],
     [ "end\\"                       => "end\\" ],
    ) {
    my($in, $expect) = @$_;
    is(show("$in\n", $omit), "$expect\n", $in =~ s/\r/\\r/gr =~ s/\n/\\n/gr);
}

is(show("a \\* b\\\nc\n", 'mode=light'), "a \\* b\\\nc\n", 'as written by default');

# the escaped marks are not taken for emphasis, and those around them are
my $bold = show("**a\\*b** \\*c\\*\n", "$omit,bold=R,italic=G,emphasis_mark=", 1);
like($bold, qr/\e\[31m\S*a\S*\*\S*b/, 'escape in bold');
unlike($bold, qr/\e\[32m/, 'escaped marks are not italic');

# a table: \| is a pipe in a cell, in a code span too, one column wide
my $table = "| a | b |\n|---|---|\n| x\\|y | `p\\|q` |\n| 1\\*2 | z |\n";
for my $trim (1, 0) {
    my $out = show($table, "$omit,table_trim=$trim,rule=0");
    like($out, qr/x\|y *\| +`p\|q`/, "table_trim=$trim: escaped pipes in cells");
    like($out, qr/1\*2 *\| +z/, "table_trim=$trim: escape in a cell");
    my @col = map { /^(.*?)\| +(?:b|`p|z)/ ? length $1 : () } split /\n/, $out;
    is_deeply(\@col, [ ($col[0]) x 3 ], "table_trim=$trim: columns aligned");
}
unlike(show($table, $omit, 1), qr/\e\[25[67]m/, 'no mark is left');

# with refill, a hard line break stays without its backslash
is(show("one\\\ntwo\nthree \\* four\n", "$omit,refill=1"),
   "one\ntwo three * four\n", 'with refill') if eval { require CommonMark } || eval { require Markdown::Perl };

done_testing;
