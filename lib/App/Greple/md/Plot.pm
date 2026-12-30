package App::Greple::md::Plot;

use 5.026;
use warnings;
use utf8;

our $VERSION = "2.00_09";

=encoding utf-8

=head1 NAME

App::Greple::md::Plot - draw the graphs of pandoc-plot in a container

=head1 DESCRIPTION

Used by L<App::Greple::md::expand> for the code blocks of the classes
C<.matplotlib> and C<.plotly_python>, which B<pandoc-plot> makes into
images.

The contents of such a block are a program in Python, so it is never
run on the machine itself.  It is run in a container of B<docker>,
which has no network, can only read the files of the document (those of
its git repository, or of its directory when it is not in one), and is
stopped after a minute.

The image is C<tecolicom/texlive-pandoc-ja>, or the one given by
C<plot_image> of L<App::Greple::md>, which has to have B<pandoc>,
B<pandoc-plot>, B<python3> and the libraries the graphs use.  With a
tag it is that image, and without one the newest with a version
(C<v1.2>) on the machine, or C<latest>.

The image is not pulled.  When there is none, or B<docker> is not
running or does not answer in three seconds, the blocks are shown as
they are, with a message above each of them and on the standard error.
Nothing is said when B<docker> is not installed.

With C<plot_local=1> of L<App::Greple::md>, B<docker> is not used and
B<pandoc-plot> is run where this module is, for an image of B<docker>
which has B<mdee> and these commands in it.  B<The programs in the
document are then run as they are>: it must not be set but in a
container without network which cannot write the files outside.  It
cannot be set by a document.

The graphs are put in F<mdee-plot-UID> of the temporary directory,
which is left for the system to clean up.

A file in C<preamble=> that is not found from the directory of the
document is looked for from the one above, because the parts of a
document are often put together there when it is published.

=head1 LICENSE

This software is released under the MIT License.
L<https://opensource.org/licenses/MIT>

=cut

use Cwd qw(abs_path);
use Encode qw(encode_utf8);
use File::Basename qw(dirname);
use File::Spec;
use IO::Select;
use Time::HiRes qw(time);

our $REPOSITORY = 'tecolicom/texlive-pandoc-ja';
our $IMAGE;		# the one to be used in place of it (plot_image)
our $LOCAL;		# in a container already: run pandoc-plot here (plot_local)
our $TIMEOUT = 60;	# seconds for a graph
our $ANSWER = 3;	# seconds for docker to answer
my $trouble;		# why docker cannot be used, if it is there

# The image to be used, or undef.  docker is asked once, and not waited
# for: when it is in trouble, it may take a minute to say so.  The
# images are listed from the newest.
sub image {
    return if $LOCAL;
    state $image = do {
        my $name = length($IMAGE // '') ? $IMAGE : $REPOSITORY;
        $name =~ m{\A[a-z0-9][\w./:\@-]*\z}i or die "plot_image: $name: not a name of an image\n";
        my @found = map { /\A(\S+)\s*\z/ } capture(
            { timeout => $ANSWER }, 'docker', 'image', 'ls', '--format', '{{.Repository}}:{{.Tag}}', $name);
        my $status = $?;
        my $use = $name =~ m{[:\@][^/]*\z} ? (@found ? $name : undef)
                : (grep { /:v?\d[\d.]*\z/ } @found)[0] // (grep { /:latest\z/ } @found)[0];
        $trouble = $status >> 8 == 127 ? undef	# not installed
                 : $status ? "docker is not running or does not answer; no graph is drawn\n"
                 : "no image to draw graphs; to get it: docker pull $name\n" if not defined $use;
        $use // '';
    };
    length $image ? $image : undef;
}

# True when a graph can be drawn
sub ready { $LOCAL ? ! defined trouble() : defined image() }

# What to tell when no graph is drawn because of docker, or because of
# the commands when it is not used, or undef
sub trouble {
    if ($LOCAL) {
        my @none = grep { ! defined in_path($_) } qw(timeout pandoc pandoc-plot);
        return @none ? "plot_local: @none not found; no graph is drawn\n" : undef;
    }
    image();
    $trouble;
}

# The path of a command, not one in a relative directory of PATH
sub in_path {
    my $name = shift;
    my($path) = grep { m{^/} && -f && -x _ } map { "$_/$name" } split /:/, $ENV{PATH} // '';
    $path;
}

# The lines a command writes, without its errors; none when it fails or
# does not end in the seconds of timeout
sub capture {
    my $opt = ref $_[0] ? shift : {};
    my @command = @_;
    my $pid = open(my $fh, '-|') // return;
    if ($pid == 0) {
        open STDERR, '>', File::Spec->devnull;
        no warnings 'exec';
        exec { $command[0] } @command or do { require POSIX; POSIX::_exit(127) };
    }
    my $end = $opt->{timeout} && time + $opt->{timeout};
    my $select = IO::Select->new($fh);
    my $out = '';
    while (1) {
        if ($end) {
            my $left = $end - time;
            if ($left <= 0) {
                kill KILL => $pid;
                last;
            }
            $select->can_read($left) or next;
        }
        my $n = sysread $fh, $out, 4096, length $out;
        last if defined $n ? $n == 0 : ! $!{EINTR};
    }
    close $fh ? $out =~ /^.*\n?/mg : ();
}

sub cache_dir {
    my $dir = File::Spec->catdir($ENV{MDEE_CACHE_DIR} || File::Spec->tmpdir, "mdee-plot-$<");
    mkdir $dir, 0700;
    -d $dir && ! -l $dir && -o $dir ? $dir : undef;
}

# The text after the fence with the preamble as found from $dir
sub fix_preamble {
    my($info, $dir) = @_;
    $info =~ s{(?<=\s)(preamble=(["']?))([^\s"'\}]+)}{
        my($key, $path) = ($1, $3);
        my $p = encode_utf8($path);
        $key . ($path !~ m{^/} && ! -e "$dir/$p" && -e "$dir/../$p" ? "../$path" : $path);
    }er;
}

# What pandoc-plot says, without its name on each line.  When the
# program failed, the line of the block and what python said of it: the
# rest is of the file made of the block and of the libraries.
sub script_error {
    my $err = shift =~ s/^\[pandoc-plot\] \w+\h*\| ?//mgr;
    my($python) = $err =~ /^\*{7}\h*\n(.*?\n)\*{7}\h*$/ms or return $err;
    my($said) = $python =~ /^(\S[^\n]*(?:\n(?!\S)[^\n]*)*)\z/m or return $err;
    my @code = $python =~ /^\h+File "[^"\n]*pandocplot[^"\n]*", line \d+[^\n]*\n\h*(\S[^\n]*\n)/mg;
    ($code[-1] // '') . $said =~ s/\s+\z/\n/r;
}

# Draw a block: the wait status, the Markdown of the image and the errors
sub draw {
    my($run, $file, $info, $body) = @_;
    my $cache = cache_dir() // return (1 << 8, '', "Error: no directory for the graphs\n");
    my $dir = abs_path(defined $file ? dirname($file) : '.');
    my($top) = capture('git', '-C', $dir, 'rev-parse', '--show-toplevel');
    chomp $top if defined $top;
    $top = $dir if not defined $top or index("$dir/", "$top/") != 0;
    my $in = File::Temp->new(TEMPLATE => 'in-XXXXXXXX', DIR => $cache, SUFFIX => '.md');
    my $conf = File::Temp->new(TEMPLATE => 'plot-XXXXXXXX', DIR => $cache, SUFFIX => '.yml');
    my $fence = '~' x (3 + length join '', $body =~ /~+/g);
    print $in encode_utf8("$fence" . fix_preamble($info, $dir) . "\n$body\n$fence\n");
    my $plots = $LOCAL ? $cache : '/plots';
    print $conf "directory: '", $plots =~ s/'/''/gr, "'\n";
    close $_ for $in, $conf;
    my($in_name, $conf_name) = map { (File::Spec->splitpath($_->filename))[2] } $in, $conf;
    my @docker = $LOCAL ? in_path('timeout') : (
        qw(docker run --rm --network none --cap-drop ALL --security-opt no-new-privileges),
        '--user', "$<:" . (split ' ', $()[0], qw(--env HOME=/tmp),
        '--volume', "$top:/work:ro", '--volume', "$cache:/plots",
        '--workdir', '/work' . substr($dir, length $top),
        '--entrypoint', 'timeout', image());
    # by their paths: pandoc takes a filter in the directory of the
    # document first
    my($pandoc, $filter) = map { $LOCAL ? in_path($_) : $_ } qw(pandoc pandoc-plot);
    my($status, $out, $err) = $run->(
        [ @docker, $TIMEOUT, $pandoc,
          qw(-f markdown -t markdown-raw_html --wrap=none --filter), $filter,
          '-M', "plot-configuration=$plots/$conf_name", "$plots/$in_name" ],
        $LOCAL ? $file : undef, '', '');
    return ($status, $out, $status >> 8 == 124 ? "Error: stopped after $TIMEOUT seconds\n" : $err) if $status;
    my($line) = $out =~ /^(!\[.*\]\(\Q$plots\E\/.*)$/m
        or return (1 << 8, '', $err =~ /\S/ ? script_error($err) : "Error: no graph is made\n");
    (0, $line =~ s{\]\(\K\Q$plots\E/}{$cache/}r . "\n", $err);
}

1;
