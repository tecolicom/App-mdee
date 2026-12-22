package t::Full;

# Each run of mdee or greple takes some time, and those who install the
# distribution have to wait for all the tests.  What does not depend on
# the machine is tested by the author, for a release, in CI and by CPAN
# Testers only: $FULL is true for them, and "use t::Full 'only'" skips
# the whole file for the others.  AUTHOR_TESTING=1 prove -l t runs all.

use v5.14;
use warnings;

our $FULL = grep { $ENV{$_} }
    qw(AUTHOR_TESTING RELEASE_TESTING AUTOMATED_TESTING CI);

sub import {
    my($class, $only) = @_;
    no strict 'refs';
    *{caller() . '::FULL'} = \$FULL;
    if ($only and !$FULL) {
	require Test::More;
	Test::More::plan(skip_all => 'AUTHOR_TESTING=1 runs this test');
    }
}

1;
