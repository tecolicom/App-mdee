use strict;
use warnings;
use utf8;
use Test::More;
use open qw(:std :encoding(utf-8));
use File::Temp qw(tempfile);

use lib '.';
use t::Util;
use App::Greple::md;

# TeX in the text is shown as it is written (raw_tex, 1 by default), as
# pandoc takes it for raw TeX.

sub found {
    my %l = App::Greple::md::raw_tex($_[0]);
    join ' ', sort { $a <=> $b } keys %l;
}

my $table = <<'END';
\begin{table}
  \caption{表 \label{tbl:x}}
  \begin{tabular}[]{r l}
    1 & **a** \\
    2 & 100\% \\

    3 & \{ \\
  \end{tabular}
\end{table}
END
my $macro = <<'END';
\newcommand{\記事一覧}[2]{
  % a comment with {
  #1 & #2 \\
}
\記事一覧{one}{
  1 & a long long long line \\
  2 & x_y_z \\
}
END

is(found($table), join(' ', 1 .. 9), 'an environment');
is(found($macro), join(' ', 1 .. 8), 'commands, one right below the other');
is(found("text\n\n\\clearpage\n\ntext\n"), '3', 'a command alone');
is(found("text\n\n\\clearpage\r\n\r\ntext\r\n"), '3', 'CRLF');
is(found("<!-- c -->\n\\clearpage\n"), '2', 'right below a comment');
is(found("::: ja\n\\clearpage\n:::\n"), '2', 'in a container');
is(found("\\vspace{1cm} % space\n"), '1', 'a comment after a command');
for (
    [ 'text after a command',   "\\LaTeX{} is good\nand more\n" ],
    [ 'inside a paragraph',     "text\n\\clearpage\nmore\n" ],
    [ 'braces not closed',      "\\foo{\ntext\n" ],
    [ 'an environment not closed', "\\begin{x}\ntext\n" ],
    [ 'an escape',              "\\* a\n\n\\_b_\n" ],
    [ 'a fenced code block',    "```{=latex}\n$table```\n" ],
    [ 'indented code',          "    \\foo\n" ],
    [ 'a comment',              "<!--\n\n\\foo\n\n-->\n" ],
) {
    my($name, $text) = @$_;
    is(found($text), '', "$name: not raw TeX");
}

sub show {
    my($config, $text) = @_;
    my($fh, $file) = tempfile(SUFFIX => '.md', UNLINK => 1);
    binmode $fh, ':encoding(utf-8)';
    print $fh $text;
    close $fh;
    my $out = run("'-Mmd::config($config)' --cm emphasis_mark='sub{\"\"}' -- $file")->stdout;
    $out =~ s/\e\[[\d;]*[mK]//g;
    $out;
}

my $c = 'fold=1,fold_width=20,table_width=20,omit=escape';
for my $config ("$c,refill=1", $c, "$c,refill=1,table=0", "$c,refill=1,intact=table") {
    is(show($config, "$table\n$macro"), "$table\n$macro", "as written: $config");
}
like(show("$c,refill=1", "$macro\na\nb\n"), qr/\n\na b\n\z/, 'the paragraph below is joined');
is(show('refill=1,raw_tex=0', "\\foo{\n a \\\\ b\n}\n"), "\\foo{ a \\\\ b }\n", 'raw_tex=0: a paragraph');

done_testing;
