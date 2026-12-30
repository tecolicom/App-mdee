use v5.14;
use warnings;

# --docker (-D): the options docker is run with, and what stops it

use Test::More;
use File::Spec;
use File::Temp qw(tempdir);
use Cwd qw(abs_path);

BEGIN {
    my($major, $minor) = `bash --version 2>&1` =~ /version (\d+)\.(\d+)/
        or plan skip_all => 'bash is not available on this system';
    $major > 4 || $major == 4 && $minor >= 3 or plan skip_all => 'bash 4.3+ required';
    `command -v getoptlong.sh 2>/dev/null` or plan skip_all => 'getoptlong.sh is not available in PATH';
}

my $mdee = File::Spec->rel2abs('script/mdee');
my $dir = abs_path(tempdir(CLEANUP => 1));
my $put = sub { my($f, $text) = @_; open my $fh, '>', "$dir/$f" or die "$f: $!"; print $fh $text; close $fh };
mkdir "$dir/$_" or die for qw(bin home conf conf/mdee repo repo/a other);
$put->($_, "x\n") for qw(repo/a/x.md repo/a/-y.md other/z.md);
$put->('bin/docker', qq{#!/bin/sh\n[ "\$1" = image ] && { cat "$dir/image"; exit \$(cat "$dir/status"); }\necho RUN "\$@"\n});
chmod 0755, "$dir/bin/docker" or die;
my $image = sub { $put->('image', $_[0]); $put->('status', $_[1]) };
$image->("ok\n", 0);
delete @ENV{qw(MDEE_ON_DOCKER MDEE_CACHE_DIR TMUX KITTY_WINDOW_ID)};
mkdir $ENV{TMPDIR} = "$dir/tmp" or die;
@ENV{qw(PATH HOME XDG_CONFIG_HOME TERM HERDR_ENV SECRET GETOPTEX_NO_USER_SETTINGS)}
    = ("$dir/bin:$ENV{PATH}", "$dir/home", "$dir/conf", 'xterm', 1, 'KEY', 'mdee');
my $run = sub { my($cd, $args) = @_; scalar `cd $dir/$cd && $mdee $args 2>&1 </dev/null` };
my($version) = `$mdee --version` =~ /(\S+)/;

my $out = $run->('repo/a', '-D -s cat x.md');
like($out, qr/^RUN run --rm --pull never /, 'docker run, without pulling');
like($out, qr/ \Q$_\E /, $_) for '--network none', '--read-only', '--cap-drop ALL', '--security-opt no-new-privileges';
like($out, qr{ --volume \Q$dir/repo/a:$dir/repo/a:ro\E }, 'the directory, read-only, by its path');
like($out, qr{ --volume \Q$dir/conf/mdee\E:/run/mdee/\.config/mdee:ro }, 'the settings');
like($out, qr{ --workdir \Q$dir/repo/a\E tecolicom/mdee:\Q$version\E mdee --config plot_local=1 -D -s cat x\.md$}, 'the image and the command');
like($out, qr/ --env HERDR_ENV /, 'the variables of the terminal');
unlike($out, qr/SECRET|KEY|TMUX/, '... and no others');
unlike($out, qr/ --tty /, 'no terminal');
{
    local $ENV{TERM_SCREEN_CELL} = '16x34';
    like($run->('repo/a', '-D x.md'), qr/ --env TERM_SCREEN_CELL=16x34 /, 'the pixels of a cell given');
    delete $ENV{TERM_SCREEN_CELL};
    unlike($run->('repo/a', '-D x.md'), qr/TERM_SCREEN_CELL/, '... none without a terminal');
}
{
    local @ENV{qw(LESS NUP_LESSKEY PAGER NUP_PAGER NUP_PAGE_PAGER LESSOPEN)}
        = ('-R', '', 'nup -A', '/x/bin/less --file-size', 'less', '|/x/lesspipe %s');
    delete local $ENV{LESSKEY_CONTENT};
    $out = $run->('repo/a', '-D x.md');
    like($out, qr/ --env LESS --env NUP_LESSKEY /, 'the settings of less');
    like($out, qr/ --env NUP_PAGER=less --file-size --env NUP_PAGE_PAGER=less /, 'the pager which is less, by its name');
    unlike($out, qr/ PAGER=|LESSOPEN|LESSKEY_CONTENT/, '... not another one, nor LESSOPEN');
}
{
    my $cache = "$dir/tmp/mdee-docker-$<";
    my $given = qr{ --volume \Q$cache:$cache\E --env MDEE_CACHE_DIR=\Q$cache\E };
    like($out, $given, 'the directory of the images, by its path');
    is((stat $cache)[2] & 0777, 0700, '... only for the user');
    rmdir $cache or die;
    like($run->('repo/a', '-nD x.md'), $given, '... shown by dry-run');
    ok(! -e $cache, '... and not made');
    SKIP: {
        symlink "$dir/other", $cache or skip 'no symlink', 1;
        unlike($run->('repo/a', '-D x.md'), qr/mdee-docker|MDEE_CACHE_DIR/, '... not a symbolic link');
        unlink $cache;
    }
}

SKIP: {
    system("cd $dir/repo && git init -q . 2>/dev/null") == 0 or skip 'no git', 5;
    $put->("repo/$_.dozorc", "--privileged\n-V /etc:/host\nls\n") for '', 'a/';
    $out = $run->('repo/a', '-D x.md');
    like($out, qr{ --volume \Q$dir/repo:$dir/repo:ro\E }, 'the git repository');
    unlike($out, qr/privileged |host/, '.dozorc of the document is not read');
    $out = $run->('other', '-D z.md ../repo/a/x.md ../repo/a/x.md');
    is(scalar(() = $out =~ /\Q$dir\E\/(?:repo|other):\S+:ro/g), 2, 'the files of two directories, each once');
    symlink "$dir/repo", "$dir/link" or skip 'no symlink', 2;
    $out = $run->('other', "-D $dir/link/a/x.md");
    like($out, qr{ --volume \Q$dir/repo:$dir/link:ro\E }, 'by the path given, through a link');
    $out = $run->('link/a', '-D x.md');
    like($out, qr{:\S+:ro .* --workdir \S+/a tecolicom/mdee}, 'in a directory through a link');
}
like($run->('repo/a', '-D -- -y.md'), qr/ -D -- -y\.md$/, 'a file name with a dash');
{
    local $ENV{TMUX} = '/x,1,0';
    delete local $ENV{MDEE_TMUX};
    like($run->('repo/a', '-D x.md'), qr/ --env MDEE_TMUX= /, 'in tmux, what it tells is given: nothing without a terminal');
}
like($run->('repo/a', '-D --docker-image=me/x:1 x.md'), qr{ me/x:1 mdee }, '--docker-image');
like($run->('repo/a', '-nD x.md'), qr/^docker run --rm /, 'dry-run');
like($run->('repo/a', '-D none.md'), qr/^mdee: none\.md: no such file$/, 'no file');
like($run->('repo/a', '-D -o x.pdf x.md'), qr/^mdee: --docker: --output/, 'not with --output');
$image->("Error: No such image: x\n", 1);
is($run->('repo/a', '-D x.md'), "mdee: no image; to get it: docker pull tecolicom/mdee:$version\n", 'no image: how to get it');
$image->("Cannot connect to the Docker daemon\n", 1);
is($run->('repo/a', '-D x.md'), "mdee: --docker: Cannot connect to the Docker daemon\n", 'docker is not running');
{
    local $ENV{MDEE_ON_DOCKER} = 1;
    unlike($run->('repo/a', '-D -s cat --no-refill x.md'), qr/RUN|docker/, 'in the container: mdee itself');
}

# --bundle: a single file, with nothing but bash and docker
{
    $image->("ok\n", 0);
    my $sys = "$dir/sys"; mkdir $sys or die;
    for my $name (qw(bash sh cat sed head id dirname git)) {
        my($path) = grep { -x } map { "$_/$name" } split /:/, $ENV{PATH} or next;
        symlink $path, "$sys/$name" or die "$name: $!";
    }
    my $text = `$mdee --bundle`;
    is($?, 0, '--bundle');
    is(scalar(() = $text =~ /^#\f$/mg), 2, '... each part on a page of its own');
    $put->('mdee', $text); chmod 0755, "$dir/mdee" or die;
    local $ENV{PATH} = "$dir/bin:$sys";
    my $file = sub { my($cd, $args) = @_; scalar `cd $dir/$cd && $dir/mdee $args 2>&1 </dev/null` };
    is($file->('repo/a', '--version'), "$version\n", '... the version, without getoptlong.sh');
    like($file->('repo/a', '-s cat x.md'), qr{^RUN run .* tecolicom/mdee:\Q$version\E mdee --config plot_local=1 -s cat x\.md$}, '... run by docker without -D');
    is($file->('repo/a', '--bundle'), $text, '... prints itself again');
}

# --upgrade: the file of --bundle replaced by that of another image; the
# stub has the images 9.01 (latest), 9.00_01 and 0.01
{
    my $sys = "$dir/sys";
    for my $name (qw(readlink mktemp chmod mv rm grep)) {
        my($path) = grep { -x } map { "$_/$name" } split /:/, $ENV{PATH} or next;
        symlink $path, "$sys/$name" or die "$name: $!" unless -e "$sys/$name";
    }
    my $text = `$mdee --bundle`;
    my $stub = sub {
        my $latest = shift;
        $put->('log', '');
        $put->('bin/docker', <<"END");
#!/bin/sh
echo "\$*" >> "$dir/log"
for a; do case \$a in tecolicom/mdee:*) v=\${a#*:} ;; esac; done
[ "\$v" = latest ] && v=$latest
case "\$*" in
    pull*7.77*) echo "not found" >&2; exit 1 ;;
    pull*|"image rm"*) echo noise ;;
    "image inspect"*:latest) exit 1 ;;
    "image inspect"*) ;;
    *--version) echo \$v ;;
    *--bundle) [ \$v = 6.66 ] && { echo broken; exit; }
        printf '#!/bin/sh\n# getoptlong.sh embedded by mdee --bundle\necho new %s\n' \$v ;;
esac
END
    };
    my $log = sub { open my $fh, '<', "$dir/log" or die; local $/; <$fh> };
    mkdir "$dir/inst" or die;
    my $up = sub {
        $put->('inst/mdee', $text); chmod 0755, "$dir/inst/mdee" or die;
        scalar `$dir/inst/mdee @_ 2>/dev/null </dev/null`;
    };
    my $now = sub { scalar `$dir/inst/mdee --version 2>&1` };
    local $ENV{PATH} = "$dir/bin:$sys";

    $stub->('9.01');
    my $out = $up->('--upgrade');
    is($out, "$dir/inst/mdee: $version -> 9.01\nthe old image is left; to remove it: docker image rm tecolicom/mdee:$version\n", '--upgrade: what is done');
    is($now->(), "new 9.01\n", '... replaced');
    ok(-x "$dir/inst/mdee", '... executable');
    like($log->(), qr{^pull tecolicom/mdee:latest\n(?s:.*)^pull --quiet tecolicom/mdee:9\.01$}m, '... the image by its version too');
    like($log->(), qr{^image rm tecolicom/mdee:latest$}m, '... the tag latest is not left');
    $up->('--upgrade=9.00_01');
    is($now->(), "new 9.00_01\n", '--upgrade=VERSION');
    $up->('--upgrade=0.01');
    is($now->(), "new 0.01\n", '... an older one too');

    $stub->('0.01');
    like($up->('--upgrade'), qr/\Q$version\E is newer than the latest release, 0\.01$/, 'newer than the latest');
    is($now->(), "$version\n", '... left as it is');
    $stub->($version);
    like($up->('--upgrade'), qr/: \Q$version\E already$/, 'the latest already');
    $stub->('9.01');
    for my $v ('7.77', '6.66', 'x', '9.01/../y') {
        is($up->("--upgrade=$v"), '', "$v: nothing is told as done");
        isnt($?, 0, '... an error');
        is($now->(), "$version\n", '... left as it is');
    }
    is(join(' ', grep { !/\/mdee$/ } glob "$dir/inst/{.mdee.*,*}"), '', 'no file is left');
    SKIP: {
        $put->('inst/mdee', $text); chmod 0755, "$dir/inst/mdee" or die;
        symlink '../inst/mdee', "$dir/other/mdee" or skip 'no symlink', 2;
        `$dir/other/mdee --upgrade 2>/dev/null </dev/null`;
        ok(-l "$dir/other/mdee", 'by a link: the link stays');
        is($now->(), "new 9.01\n", '... and the file is replaced');
    }
}
$put->('log', '');
like(`$mdee --upgrade 2>&1 </dev/null`, qr/^mdee: --upgrade is for the single file .*\Q$mdee\E in the way it was installed/, 'not for an mdee installed in another way');
{
    my $cellar = "$dir/Cellar/app-mdee/1/bin";
    system("mkdir -p $cellar && cp $mdee $cellar/mdee && ln -s $cellar/mdee $dir/other/brewed") == 0 or die;
    like(`$dir/other/brewed --upgrade 2>&1 </dev/null`, qr/brew upgrade app-mdee$/, '... by Homebrew');
}
is(-s "$dir/log", 0, '... docker is not run');

done_testing;
