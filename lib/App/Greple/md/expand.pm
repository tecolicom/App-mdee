package App::Greple::md::expand;

use 5.026;
use warnings;
use utf8;

our $VERSION = "2.00_02";

=encoding utf-8

=head1 NAME

App::Greple::md::expand - show what a command makes of a code block

=head1 SYNOPSIS

    mdee file.md

    # ~/.config/mdee/config.sh
    expand_command[csv]='csv2md'

=head1 DESCRIPTION

A document may have code blocks which a filter turns into text, tables
or images when it is published.  The function B<expand>, for the
C<--begin> option of L<App::Greple::md>, runs a command for each fenced
code block of a class, and puts the Markdown which the command writes in
place of the block.  The rest of the document is not touched, but for
the parts in other languages (see L</LANGUAGE>).

The class is the language after the fence (C<```csv>), or a class in the
attributes of pandoc (C<```{.csv #id key="value"}>).  Blocks in other
code blocks and in HTML comments are left as they are.

=head1 LANGUAGE

When the front matter has C<lang>, as C<lang: ja>, the parts of the
document in another language are left out:

    ::: ja
    The text in Japanese
    :::
    ::: en
    The text in English
    :::

The class of such a part is a language of two letters, with or without
a region (C<pt-BR>).  The lines of the part shown are put in the text
without the fences.  A part which has other fences of colons in it is
left as it is.  Without C<lang>, all are shown as they are.

=head1 COMMANDS

These are run when they are found, and the blocks are shown as they are
when not:

=over 4

=item C<embedz>

B<pandoc-embedz>, a filter of B<pandoc>, 1.1.0 or later (with
C<embedz-preview> in its C<--help>).  Pandoc is run once for all the
blocks, and tells where they are, so that those in a list or a quote are expanded as
well.  An C<embedz> block made by a block is shown as it is.  When the
filter or B<pandoc> is not installed, or the filter is too old, it is
told above the first block and on the standard error.

=item C<matplotlib>, C<plotly_python>

B<pandoc-plot> in a container.  See L<App::Greple::md::Plot>.

=back

Others are given in the environment variable C<MDEE_EXPAND>, as
C<CLASS=COMMAND> with a record separator (C<\036>) after each; they are
used in place of the above, and an empty one turns it off.  L<mdee>
makes it from the array C<expand_command> of F<config.sh>.

Such a command is run by the shell in the directory of the document, once for
each block:

=over 4

=item *

The contents of the block are its standard input.

=item *

The first argument is the text after the fence, as
C<{.csv #id key="value"}>.

=item *

The second argument is the name of the document, without its directory.
There is none for the standard input.

=item *

The Markdown to be shown is taken from the standard output.  Blocks in
it are expanded as well, up to five times.

=item *

When nothing is written, an HTML comment with the text after the fence
is left, so that it is seen that a block is there.

=item *

When the exit status is not 0, the block is shown as it is, with the
error message above it, in a box with the class on its top.  That of an
C<embedz> block in a list or a quote is below it.

=back

What the command writes to the standard error when it does not fail goes
to that of B<mdee>, each line once.

A document cannot name a command.  But a command may run what is in the
block, and the blocks are expanded when a document is only looked at:
give one which is safe with a document of someone else, as those above
are made to be.

=head1 SEE ALSO

L<App::Greple::md>, L<App::Greple::md::Plot>, L<App::mdee>

=head1 LICENSE

This software is released under the MIT License.
L<https://opensource.org/licenses/MIT>

=cut

use Encode qw(encode_utf8 decode);
use File::Basename qw(basename dirname);
use File::Temp;
use App::Greple::Common qw(FILELABEL);
use App::Greple::md::Plot;

my $DEPTH = 5;
my $ERROR_LINES = 5;

my $BLOCK = qr{
    ^ [ ]{0,3} <!-- (?s:.*?) --> (*SKIP)(*FAIL)
    |
    ^ (?<indent> [ ]{0,3} ) (?<fence> (?<fc>[`~]) \g{fc}{2,}+ ) \h* (?<info> .*? ) \h* \R
    (?<body> (?s:.*?) )
    ^ [ ]{0,3} \g{fence} \g{fc}*+ \h* (?: \R | \z )
}xm;

# The commands which are used when they are found: ready tells it, once,
# when there is a block of the class.  When it is not ready, why gives
# the error to be shown with each block, if any, which is told on the
# standard error as well: it is about the machine, not the document.
my %plot = (
    ready => sub { defined App::Greple::md::Plot::image() },
    why   => \&App::Greple::md::Plot::trouble,
    call  => sub { App::Greple::md::Plot::draw(\&run, @_) },
);
my $embedz_told;    # in this document
our %DEFAULT = (
    embedz => {
        ready => sub { not defined embedz_trouble() },
        # with the first block only: a document may have many
        why   => sub { $embedz_told++ ? undef : embedz_trouble() },
    },
    matplotlib    => \%plot,
    plotly_python => \%plot,
);

# A fenced code block in a part of a language
my $BLOCK_IN = qr/^ {0,3}(?<f>(?<fd>[`~])\g{fd}{2,}+).*\R(?s:.*?)^ {0,3}\g{f}\g{fd}*+\h*\R/m;

sub commands {
    my %command = (%DEFAULT, map { /\A([^=]+)=(.*)\z/s ? ($1 => $2) : () }
                   split /\036/, decode('UTF-8', $ENV{MDEE_EXPAND} // ''));
    delete @command{grep { $command{$_} eq '' } keys %command};
    %command;
}

# The command for a class, or undef when there is none or it is not found
sub command_for {
    my($command, $class) = @_;
    my $c = $command->{$class} // return;
    ref $c or return $c;
    return $c->{call} if ready($c);
    my $why = $c->{why} && $c->{why}->() // return;
    tell_once("mdee: $why");
    sub { (1 << 8, '', $why) };
}

sub ready {
    my $c = shift;
    state %ready;
    $ready{$c} //= $c->{ready}->() ? 1 : 0;
}

# A command in PATH, but not in a directory relative to the current one
sub in_path {
    my $name = shift;
    my($path) = grep { m{^/} && -f && -x _ } map { "$_/$name" } split /:/, $ENV{PATH} // '';
    $path;
}

# Why the embedz blocks cannot be expanded, or undef.  A filter without
# embedz-preview has no sandbox.
sub embedz_trouble {
    state $why = do {
        my $filter = embedz_filter();
        my $what = ! defined $filter   ? 'pandoc-embedz is not installed'
                 : ! in_path('pandoc') ? 'pandoc is not installed'
                 : ! (grep { /\bembedz-preview\b/ } App::Greple::md::Plot::capture($filter, '--help'))
                 ? 'pandoc-embedz is too old, without embedz-preview' : '';
        $what && "$what; the embedz blocks are shown as they are\n";
    };
    length $why ? $why : undef;
}

# By its path: pandoc takes a filter in the directory of the document first
sub embedz_filter { in_path('pandoc-embedz') }

# Leave out the parts (::: xx) which are not in the language of the
# front matter, and the fences of those which are.
sub select_language {
    my $text = shift;
    my($front) = $text =~ /\A---\h*\R(?!\h*\R)((?s:.*?))^(?:---|\.\.\.)\h*$/m or return $text;
    my($lang) = $front =~ /^lang:\h*["']?([A-Za-z]{2}(?:-\w+)*)["']?\h*(?:#.*)?\r?$/m or return $text;
    $text =~ s{
        (?<code> $BLOCK ) (*SKIP)(*FAIL)
        |
        ^ (?<mark> :{3,} ) \h+ (?: (?<l> [a-z]{2}(?:-[A-Z]{2})? ) | \{ \h* \. (?<l> [a-z]{2}(?:-[A-Z]{2})? ) \h* \} ) \h* \R
        (?<part> (?: $BLOCK_IN | (?! :::) .* \R )*? )
        \g{mark} \h* (?: \R | \z )
    }{ same_language($+{l}, $lang) ? $+{part} : '' }gexmr;
}

# ja is the same as ja-JP, but pt-BR is not pt-PT
sub same_language {
    my($a, $b) = map { [ split /-/, lc ] } @_;
    $a->[0] eq $b->[0] and (@$a < 2 || @$b < 2 || $a->[-1] eq $b->[-1]);
}

# The classes in the text after a fence.  Quoted values are not looked at.
sub classes {
    my $info = shift;
    $info =~ s/"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'//g;
    my @class;
    push @class, $1 if $info =~ /\A([^\s{}]+)/;
    push @class, $1 =~ /(?<!\S)\.([^\s{}.]\S*)/g if $info =~ /\{(.*)\}/;
    @class;
}

# Run the command for a block: the status, the output and the errors.  A
# command is a line for the shell, a list of words or a function.
sub run {
    my($command, $file, $info, $body) = @_;
    return $command->($file, $info, $body) if ref $command eq 'CODE';
    my($in, $out, $err) = map { File::Temp->new } 1..3;
    binmode $in;
    print $in encode_utf8($body);
    $in->flush;
    my @arg = map { utf8::is_utf8($_) ? encode_utf8($_) : $_ }
        $info, defined $file ? basename($file) : ();
    my $pid = fork // die "expand: fork: $!\n";
    if ($pid == 0) {
        require POSIX;
        chdir dirname($file) or POSIX::_exit(127) if defined $file;
        open STDIN,  '<', $in->filename  or POSIX::_exit(127);
        open STDOUT, '>', $out->filename or POSIX::_exit(127);
        open STDERR, '>', $err->filename or POSIX::_exit(127);
        no warnings 'exec';
        my @command = ref $command ? @$command : ('sh', '-c', encode_utf8("$command \"\$@\""), 'sh', @arg);
        exec { $command[0] } @command or POSIX::_exit(127);
    }
    waitpid $pid, 0;
    my $status = $?;
    ($status, map {
        open my $fh, '<:raw', $_->filename or die "expand: $!\n";
        local($/, $_);
        $_ = decode('UTF-8', scalar(<$fh>) // '');
        s/\r\n/\n/g;
        # nothing but colors goes to the terminal, as from a file
        App::Greple::md::remove_controls() if defined &App::Greple::md::remove_controls;
        $_;
    } $out, $err);
}

# The lines of a message which tell the error
sub error_lines {
    my @line = grep { /\w/ } split /\n/, shift;
    my($first) = grep { $line[$_] =~ /\berror:/i and $line[$_] !~ /\bwarning\b/i } 0 .. $#line;
    splice @line, 0, $first if defined $first;
    @line > $ERROR_LINES ? @line[0 .. $ERROR_LINES - 1] : @line;
}

# greple may have put an encoding on the standard error
sub message {
    my $text = shift;
    print STDERR +(grep { /utf-?8/i } PerlIO::get_layers(*STDERR, output => 1)) ? $text : encode_utf8($text);
}

sub progress {
    -t STDERR ? print STDERR "\r\e[K", @_ : ();
}

# The text of a comment which tells that a block without output is there
sub empty_mark { '<!-- ' . ($_[0] =~ s/--+/-/gr) . ' -->' }

# The code block of an error.  With the mark in it, md.pm shows it as a
# note in a box; in a list or a quote it stays a code block.
sub error_block {
    my($class, @error) = @_;
    my $fence = '~' x (3 + length join '', "@error" =~ /~+/g);
    my $mark = $App::Greple::md::ERROR_MARK // '';
    ("$fence $mark$class error", @error, $fence);
}

# Messages of a command which does not fail, each line once
sub tell_once {
    state %told;
    message("$_\n") for grep { /\S/ and not $told{$_}++ } split /\n/, shift;
}

# The Div elements with the results of the embedz blocks, in order, and
# whether each is in a list or a quote
sub embedz_results {
    my($x, $nested) = @_;
    return map { embedz_results($_, $nested) } @$x if ref $x eq 'ARRAY';
    return if ref $x ne 'HASH';
    my($t, $c) = @{$x}{qw(t c)};
    if (($t // '') eq 'Div') {
        my($class, %a) = ($c->[0][1], map { @$_ } @{$c->[0][2]});
        my $raw = $c->[1][0];
        if ($a{'data-status'} and $a{'data-pos'} and ($raw->{t} // '') eq 'RawBlock'
            and grep { $_ eq 'embedz' } @$class) {
            my @pos = $a{'data-pos'} =~ /(\d+):(\d+)-(\d+):(\d+)/g or return;
            return { from => $pos[0], to => $pos[-1] == 1 ? $pos[-2] - 1 : $pos[-2], nested => $nested,
                     status => $a{'data-status'}, text => $raw->{c}[1] };
        }
    }
    embedz_results($c, $nested || ($t // '') =~ /List\z|\ABlockQuote\z/);
}

# All the embedz blocks at once: pandoc finds them and tells where they
# are, and the lines of each are replaced.
sub expand_embedz {
    my($text, $file) = @_;
    progress('expand: embedz');
    my($status, $out, $err) = run(
        [ 'pandoc', '-f', 'commonmark_x+sourcepos', '-t', 'json',
          '--filter', embedz_filter(), '-M', 'embedz-preview=true' ], $file, '', $text);
    progress();
    # nothing is known of the blocks: each has the error
    if ($status) {
        my $c = { ready => sub { 1 }, call => sub { ($status, '', $err) } };
        return expand_text($text, { embedz => $c }, $file, 1);
    }
    tell_once($err);
    require JSON::PP;
    my @line = split /^/, $text;
    my $limit = @line;
    for my $b (reverse embedz_results(JSON::PP->new->decode($out)->{blocks}, 0)) {
        my($i, $n) = ($b->{from} - 1, $b->{to} - $b->{from} + 1);
        next if $i < 0 or $n < 1 or $i + $n > $limit;
        $limit = $i;
        my @source = @line[$i .. $i + $n - 1];
        $source[0] =~ /\A(?<prefix>.*?)[`~]{3,}\h*(?<info>.*?)\h*\R?\z/ or next;
        my($prefix, $info) = @+{qw(prefix info)};
        my @new;
        {
            local $_ = $b->{text};
            # in JSON the control characters were escaped
            App::Greple::md::remove_controls() if defined &App::Greple::md::remove_controls;
            s/\r\n/\n/g;
            if ($b->{status} ne 'ok') {
                @new = (('') x !! $b->{nested}, error_block('embedz', error_lines($_)));
            } else {
                s/\A(?:\h*\n)+//;
                s/\s+\z//;
                @new = $_ eq '' ? empty_mark($info) : split /\n/, $_, -1;
            }
        }
        # in a list or a quote: spaces for a list marker, and > again
        my $marker = $b->{nested} && $prefix =~ /[^\s>]/;
        if ($b->{nested}) {
            my $next = $prefix =~ s/[^\s>]/ /gr;
            $_ = "$next$_" for @new;
            substr($new[0], 0, length $prefix) = $prefix if $b->{status} eq 'ok';
            s/\h+\z// for @new;
        }
        $_ .= "\n" for @new;
        if ($b->{status} ne 'ok') {
            $source[-1] =~ s/(?<!\n)\z/\n/;
            # above the block, but for one after a list marker or in a quote
            $b->{nested} ? unshift @new, @source : push @new, "\n", @source;
        }
        # the text is a block of its own
        my $text = $b->{nested} ? qr/[^\s>]/ : qr/\S/;
        my $empty = sub { $_[0] < 0 || $_[0] > $#line || $line[$_[0]] !~ $text };
        my $space = $b->{nested} ? $prefix =~ s/[^\s>]/ /gr =~ s/\h+\z//r . "\n" : "\n";
        unshift @new, $space if not $marker and not $empty->($i - 1);
        push @new, $space if not $empty->($i + $n);
        splice @line, $i, $n, @new;
    }
    join '', @line;
}

sub expand_text {
    my($text, $command, $file, $depth) = @_;
    my $count = 0;
    my $spaced = -1;    # where an empty line has been put after a block
    $text =~ s{$BLOCK}{
        my $block = ${^MATCH};
        my($indent, $fence, $info, $body) = @+{qw(indent fence info body)};
        my $before = substr($text, 0, $-[0]);
        my $after  = substr($text, $+[0]);
        my($start, $end) = ($-[0], $+[0]);
        my($class, $run);
        for (classes($info)) {
            $run = command_for($command, $_) // next;
            $class = $_;
            last;
        }
        if (not defined $class) {
            $block;
        } else {
            my $n = length $indent;
            $body =~ s/^ {1,$n}//mg if $n;
            progress("expand: $class (", ++$count, ")");
            my($status, $out, $err) = run($run, $file, $info, $body);
            progress();
            my $new;
            if ($status) {
                my @error = error_lines($err);
                @error = ('exit status ' . ($status >> 8 || $status)) if not @error;
                # above the block, which may be long: the data of a graph
                $new = join "\n", (map { "$indent$_" } error_block($class, @error)), '', $block =~ s/\R\z//r;
            } else {
                tell_once($err);
                $new = $out =~ s/\A(?:\h*\n)+//r =~ s/\s+\z//r;
                if ($new eq '') {
                    $new = empty_mark($info);
                } elsif ($depth < $DEPTH) {
                    $new = expand_text("$new\n", $command, $file, $depth + 1) =~ s/\n\z//r;
                }
            }
            # the text is a block of its own
            my $above = $start == $spaced || $before =~ /(?:\A|\n\h*\n)\z/;
            my $below = $after =~ /\A(?:\h*\R|\z)/;
            $spaced = $end if not $below;
            ($above ? '' : "\n") . "$new\n" . ($below ? '' : "\n");
        }
    }gepx;
    $text;
}

sub expand {
    my %arg = @_;
    my $file = $arg{&FILELABEL};
    undef $file unless defined $file and -f $file;
    my %command = commands();
    $_ = select_language($_);
    # the default command takes all the blocks at once
    if (ref $command{embedz}) {
        my $c = delete $command{embedz};
        undef $embedz_told;
        if (/[`~]{3}.*\bembedz\b/) {
            if (ready($c)) {
                $_ = expand_embedz($_, $file);
            } else {
                $command{embedz} = $c;    # to tell why
            }
        }
    }
    $_ = expand_text($_, \%command, $file, 1);
}

1;
