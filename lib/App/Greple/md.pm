# -*- mode: perl; coding: utf-8 -*-
# vim: set fileencoding=utf-8 filetype=perl :
package App::Greple::md;

use 5.026;
use warnings;
use utf8;

our $VERSION = "2.00_11";

=encoding utf-8

=head1 NAME

App::Greple::md - Greple module for Markdown syntax highlighting

=head1 SYNOPSIS

    greple -Mmd file.md

    greple -Mmd --mode=dark -- file.md

    greple -Mmd --base-color=Crimson -- file.md

    greple -Mmd --cm h1=RD -- file.md

    greple -Mmd --no-table -- file.md

    greple -Mmd --fold -- file.md

    greple -Mmd -- --fold file.md

    greple -Mmd --refill -- file.md

=head1 DESCRIPTION

B<App::Greple::md> is a L<greple|App::Greple> module for viewing
Markdown files in the terminal with syntax highlighting.

It colorizes headings, bold, italic, strikethrough, inline code,
fenced code blocks, front matter, HTML comments, blockquotes, horizontal rules,
links, and images.  Tables are formatted with aligned columns and
optional Unicode box-drawing borders.  Long lines in list items can
be folded with proper indentation.  Links become clickable via OSC 8
terminal hyperlinks in supported terminals.

Nested elements are handled with cumulative coloring: for example,
a link inside a heading retains both its link color and the heading
background color.

For a complete Markdown viewing experience with line folding,
multi-column output, and themes, see L<App::mdee>, which uses this
module as its highlighting engine.

Control characters and escape sequences in the file, which could change
the title or the clipboard or clear the screen, are removed before
anything else, and so are not shown.  Colors stay.

=head1 COMMAND OPTIONS

The following options are defined as greple command options
(specified after C<-->).

=head2 B<--fold>

Enable text folding for list items, definition lists, block quotes
and the paragraphs joined by C<--refill>.  Long lines are wrapped
with proper indentation using L<ansifold(1)|App::ansifold> via
L<App::Greple::tee>; the continuation lines of a block quote start with
the quote marker again.
Code blocks, front matter, HTML comments, and tables are
excluded from folding.  The fold width is controlled by the
C<fold_width> config parameter (default: 80), and the run-in and
run-out widths for line breaking (kinsoku) by C<fold_runin> and
C<fold_runout> (default: 4, as in ansifold), and where a line may be
broken by C<fold_boundary>: C<word> (default) does not break inside
an alphanumeric word, C<space> not inside a sequence of non-space
characters, and C<none> breaks anywhere, as the C<--boundary> option
of ansifold.

    greple -Mmd -- --fold file.md
    greple -Mmd::config(fold_width=60) -- --fold file.md

Supported list markers: C<*>, C<+>, C<->, C<1.>, C<1)>, C<#.>, C<#)>.

The module option C<--fold> (before C<-->) enables the same folding
through the config.

=head1 MODULE OPTIONS

Module options are specified before C<--> to separate them from
greple's own options:

    greple -Mmd --mode=dark --cm h1=RD -- file.md

=head2 B<-m> I<MODE>, B<--mode>=I<MODE>

Set color mode.  Available modes are C<light> (default) and C<dark>.

    greple -Mmd -m dark -- file.md

=head2 B<-B> I<COLOR>, B<--base-color>=I<COLOR>

Override the base color used for headings, bold, links, and other
elements.  Accepts a named color (e.g., C<Crimson>, C<DarkCyan>) or a
L<Term::ANSIColor::Concise> color spec.

    greple -Mmd -B Crimson -- file.md

=head2 B<--[no-]colorize>

Enable or disable syntax highlighting.  Enabled by default.
When disabled, no color is applied to Markdown elements.

    greple -Mmd --no-colorize -- file.md

=head2 B<--[no-]fold>

Enable or disable text folding (config C<fold>).  Disabled by default.
When enabled, long lines in list items, definition lists, block
quotes and the paragraphs joined by C<--refill> are wrapped with
proper indentation.
The fold width is controlled by the C<fold_width> config parameter
(default: 80).

    greple -Mmd --fold -- file.md
    greple -Mmd::config(fold=1,fold_width=60) file.md

The greple command option of the same name, C<--fold> after C<-->,
folds the same lines once without setting the config.

=head2 B<--refill>[=I<MODE>], B<--no-refill>

Join the lines of paragraphs into one line each (see L</Paragraph
Refill>).  I<MODE> is C<commonmark> (the default without it),
C<breaks>, C<qiita>, C<zenn> or C<none>.  Disabled by default.

=head2 B<--[no-]table>

Enable or disable table formatting.  When enabled (default),
Markdown tables (3 or more consecutive pipe-delimited rows) are
formatted with aligned columns using L<App::ansicolumn>.  A C<< <br> >>
(or C<< <br/> >>, C<< <br /> >>) in a cell breaks the cell into lines
after it, and is colored with C<br_mark> (see L</Line Breaks in
Tables>); one in a code span, or escaped as C<< \<br> >>, does not.  This needs an L<App::ansicolumn> which takes
a LINE SEPARATOR (U+2028) as a line break in a cell.

    greple -Mmd --no-table -- file.md

=head2 B<--[no-]rule>

Enable or disable Unicode box-drawing characters for table borders.
When enabled (default), ASCII pipe characters (C<|>) are replaced
with vertical lines (C<E<0x2502>>), and separator row dashes become
horizontal rules (C<E<0x2500>>) with corner pieces (C<E<0x251C>>,
C<E<0x2524>>, C<E<0x253C>>).

    greple -Mmd --no-rule -- file.md

=head2 B<--colormap> I<LABEL>=I<SPEC>, B<--cm> I<LABEL>=I<SPEC>

Override the color for a specific element.  I<LABEL> is one of
the color labels listed in L</COLOR LABELS>.  I<SPEC> follows
L<Term::ANSIColor::Concise> format and supports C<sub{...}>
function specs via L<Getopt::EX::Colormap>.

    greple -Mmd --cm h1=RD -- file.md
    greple -Mmd --cm bold='${base}D' -- file.md

B<greple> has an option of the same name.  Before C<-->, C<--cm> belongs
to this module and takes the labels above.  After C<-->, or when there
is no C<-->, it is the option of B<greple>, which colors the matched
text and its own labels such as C<FILE>, and complains about the labels
of this module:

    greple -Mmd --cm h1=RD -- --cm B -E foo file.md  # h1 is red, foo blue
    greple -Mmd --cm h1=RD file.md                   # h1: Unknown label

=head2 B<--begin> I<FUNCTION>

Call I<FUNCTION> on the whole text of each file, in C<$_>, before this
module does anything to it, so that the tables and the folded lines
follow the change.  I<FUNCTION> is a C<sub{...}> or the name of a
function, as C<&func(key=value)> or C<&Package::func(key=value)>.  A
name without a package is looked for in C<main>, and then in the module
C<App::Greple::md::func>, named after the function.  The package is
loaded if the function is not defined yet.  A function that is not found
is reported with a warning and skipped.  The option can be repeated.

    greple -Mmd --begin 'sub{ s/\(C\)/\x{A9}/g }' -- file.md

Unlike the C<--begin> of B<greple> after C<-->, which runs after this
module, this one runs before it.  In a configuration file or a theme of
L<mdee>, it is given as C<pass_md+=(--begin '...')>.

L<App::Greple::md::widen> has such a function, C<&widen>.

=head2 B<--heading-markup>[=I<STEPS>], B<--hm>[=I<STEPS>]

Control inline markup processing inside headings.  By default,
headings are rendered with uniform heading color without processing
bold, italic, strikethrough, or inline code inside them.  Links
are always processed as OSC 8 hyperlinks regardless of this option.

Without an argument, all inline formatting becomes visible within
headings using cumulative coloring.  With an argument, only the
specified steps are processed inside headings.  Steps are separated
by colons.

Available steps: C<inline_code>, C<horizontal_rules>, C<bold>,
C<italic>, C<strike>.

    greple -Mmd --hm -- file.md                  # all markup
    greple -Mmd --hm=bold -- file.md              # bold only
    greple -Mmd --hm=bold:italic -- file.md       # bold and italic

=head2 B<--hashed> I<LEVEL>=I<VALUE>

Append closing hashes to headings.  For example, C<### Title>
becomes C<### Title ###>.  Set per heading level:

    greple -Mmd --hashed h3=1 --hashed h4=1 -- file.md

=head2 B<--show> I<LABEL>[=I<VALUE>]

Control which elements are highlighted.  This is useful for
focusing on specific elements or disabling unwanted highlighting.

    greple -Mmd --show bold=0 -- file.md          # disable bold
    greple -Mmd --show all= --show h1 -- file.md  # only h1

C<--show LABEL=0> or C<--show LABEL=> disables the label.
C<--show LABEL> or C<--show LABEL=1> enables it.
C<all> is a special key that sets all labels at once.

Controllable labels: C<bold>, C<italic>, C<strike>, C<code_inline>,
C<header> (h1-h6), C<horizontal_rule>, C<blockquote>,
C<definition_mark>.

The following elements are always processed and cannot be disabled:
C<comment>, C<code_block> (C<code_mark>, C<code_info>),
C<link>, C<image>, C<image_link>, C<image_missing>, C<message>,
C<source_note>, C<attribute>.
Use C<--cm LABEL=> to remove their color without disabling processing.

=head1 CONFIGURATION

Module parameters can also be set using the C<config()> function
in the C<-M> declaration:

    greple -Mmd::config(mode=dark,base_color=Crimson) file.md

Nested hash parameters use dot notation:

    greple -Mmd::config(hashed.h3=1,hashed.h4=1) file.md

Available parameters:

    mode            light or dark (default: light)
    base_color      base color override
    colorize        syntax highlighting (default: 1)
    fold            text folding (default: 0)
    fold_width      fold width in columns (default: 80)
    fold_runin      run-in width in folded lines (default: 4)
    fold_runout     run-out width in folded lines (default: 4)
    fold_boundary   where a folded line may be broken: word, space or
                    none (default: word)
    refill          join the lines of paragraphs: commonmark (or 1),
                    breaks (qiita, zenn) or none (or 0) (default: 0)
    refill_parser   cmark (the CommonMark module), mdperl (Markdown::Perl)
                    or pandoc (default: the first that is there, in
                    that order)
    raw_tex         show raw TeX as it is written (default: 1)
    pandoc_table    tables of pandoc other than pipe tables: all, none or
                    a colon separated list of simple, multiline and grid
                    (default: all)
    front_matter    show TOML and YAML front matter as a code block
                    and leave it alone with refill (default: 1)
    table           table formatting (default: 1)
    table_trim      trim cell whitespace (default: 1)
    table_width     table width in columns; cells of over-wide
                    columns are wrapped (default: 0 = off)
    table_cell      per-column widths passed to ansicolumn --cell,
                    colon separated (e.g. 0:10:<20)
    table_wrap_mark string put at the start of continuation lines
                    of wrapped cells (default: none)
    table_cell_mark string put at the start of the first line of
                    every body cell in a column that has a wrapped
                    cell (default: none)
    table_runin     run-in width in wrapped cells (default: 2)
    table_runout    run-out width in wrapped cells (default: 2)
    table_boundary  fold boundary in wrapped cells (default: word)
    table_linebreak line break mode in wrapped cells: none, runin,
                    runout or all (default: all)
    intact          parts to be kept intact by ansicolumn --intact,
                    separated by colons (default: none): "table"
                    joins the lines of a formatted table by US;
                    "image" joins an image line and the rows of its
                    image by GS, to keep them in one pane
    keep.TYPE       what of a block of the TYPE is kept in one pane,
                    joined by GS; keep.table, with intact=table:
                    none, row (the lines of a row), head (also the
                    header, its rule and the first row) or all
                    (default: head).
                    keep.heading-with: the number of lines of text kept
                    with a heading before them (default: 0, none); it
                    is told to ansicolumn by an OSC sequence at the
                    start of the heading.
                    keep.item-with: the same for a list item of one
                    line and its description, indented after an
                    empty line, and for the term of a definition
                    list and its first definition after an empty
                    line; an item folded in lines is not kept
    image_types     types of images to show, separated by colons:
                    png, jpeg, gif and svg; the rows of an image are put
                    below a line which is an image, and its data is
                    sent to the terminal (default: none, no images);
                    the width and height of an HTML <img> are its
                    size in pixels of CSS, as in a browser; see
                    Text::ANSI::Image; mermaid draws the diagrams
                    of fenced code blocks of mermaid below them
                    (App::Greple::md::Mermaid)
    image_rows      maximum rows of an image (default: 0, the
                    terminal height minus four lines)
    pane_height     the height of a pane with its border, in lines,
                    when it is not that of the terminal: an image is
                    not made higher than it (default: 0)
    image_term      size of the terminal as COLSxROWS:WxH, the
                    columns and rows and the width and height of a
                    cell in pixels (default: read from /dev/tty)
    image_tty       file to send the image data to (default: /dev/tty)
    image_osc       1: each row of an image tells its file by a private
                    OSC, for ansi2pdf, which draws the image itself
                    (default: 0)
    image_resend    a file to which the sequences that send the images
                    again by the paths of their files are appended, for
                    less to send after it switches to the alternate
                    screen (LESS_TERMCAP_ti), where kitty and Ghostty
                    do not show those sent before (default: none)
    image_tmux      1: the data of the images goes through tmux to the
                    terminal outside, by its passthrough sequence;
                    file: the paths of the images in place of the
                    data (default: 0)
    image_inline    file, data or rows: the sequences which send an
                    image are put in its rows, so that a pager sends
                    it whenever it shows them: the path of its file,
                    or the PNG itself, in the first row, or a slice of
                    it in each row (see Text::ANSI::Image); the files
                    made for them are kept in the cache of the
                    diagrams (default: none, the images are sent by
                    flush)
    image_width     the most columns that an image takes: a percentage
                    of the fold width, or of the terminal width, or a
                    number of columns; a smaller image keeps its size
                    (default: 90%)
    image_align     left or center: where an image is put in the fold
                    width, or the terminal width (default: center)
    image_room      columns at the right of the fold width, free of
                    text, over which an image is centered as well
                    (default: 0; mdee gives the run-in width)
    diagram_source  0: the code block of a diagram that is drawn
                    (mermaid in image_types) is not shown: in its
                    place, the note of what only the code says (see
                    Notes), and the diagram below it; the code of one
                    that cannot be drawn is shown all the same
                    (default: 1)
    image_source    0: the line of an image that is shown, the
                    Markdown or the HTML tags, is not shown: the
                    image is in its place; an image not found is
                    shown as it is (default: 1)
    omit            what is left out of the text, separated by
                    colons (default: none): "comment", the HTML
                    comments that are lines of their own (and an
                    empty line after one, so that no two are left),
                    "front_matter", "escape", the backslash of
                    an escape (\*) and of a hard line break, and
                    "attribute", the attributes of pandoc after a
                    heading or an image ({#id .class key="value"})
    note.KIND       border style of ansicolumn for the notes of the
                    KIND, error or source, or none for no border
                    (default: note.error=shadow-box, note.source=box)
    plot_image      image of docker in which --begin expand draws the
                    graphs of pandoc-plot (default:
                    tecolicom/texlive-pandoc-ja)
    plot_local      draw them without docker, by running the programs
                    in the document as they are; only for mdee in a
                    container (default: 0)
    mermaid_command command which draws Mermaid diagrams: mmdc of
                    mermaid-cli, mmdr of mermaid-rs-renderer, or
                    mermaidx of PyPI, by the start of its name; mmdc
                    for any other (default: mmdc, or mmdr when only
                    that is found in PATH)
    mermaid_theme   theme of Mermaid: default, dark, forest or neutral
                    (default: dark in the dark mode, or default)
    mermaid_background  background of the diagrams, a color of CSS or
                    transparent (default: #0d1117 in the dark mode,
                    or white, as GitHub shows them)
    mermaid_scale   scale of the diagrams; a larger one takes more
                    cells, up to the fold width (default: 1.5)
    table_style     lattice: column separators (default; pipe is
                    another name); 3line: columns separated by spaces,
                    a rule above and below the table and per column
                    below the header; simple: columns separated by
                    spaces, a rule per column below the header and
                    below the table
    table_gap       columns between a cell and the mark place of the
                    next column, the column separator included, or
                    auto: 2 in lattice when the table fits
                    table_width with it, unwrapped, or else 1
                    (default: auto)
    rule            box-drawing characters (default: 1)
    osc8            OSC 8 hyperlinks (default: 1)
    heading_markup  inline markup in headings (default: 0)
                    0=off, 1/all=all, or colon-separated steps
    cjk_friendly    markdown-cjk-friendly rules for * and **
                    emphasis (default: 0)
    tick_open       inline code open marker (default: `)
    tick_close      inline code close marker (default: ´)
    nofork          nofork+raw mode for code ref calls (default: 1)
    highlight       syntax highlight of fenced code: 1, the name
                    of a highlighter, or 0 (default: 1)
    hashed.h1-h6    closing hashes per level (default: 0)

=head2 Paragraph Refill

With C<refill=commonmark>, or C<refill=1>, the lines of every paragraph, block quote, list
item and definition are joined into one line before the text is
colorized.  Which lines belong together is decided by a Markdown
parser (L<App::Greple::md::Blocks>): the L<CommonMark> module, an
interface to libcmark, when it is installed, otherwise
L<Markdown::Perl>, which is pure Perl and always installed with this
module, or L<pandoc|https://pandoc.org> (2.11.3 or later) run with the
C<sourcepos> extension; C<refill_parser> chooses one.  The fences of
a fenced container (C<::: note> of pandoc, C<:::note info> of Qiita,
C<:::message alert> of Zenn), which CommonMark does not have and the
parsers take as lines of a paragraph, are found by the module itself
as a fenced code block is (the closing fence of colons only, at least
as long as the opening one) and stay on lines of their own.  A
container inside another is not looked for: the fences of the inner
one are joined with the text of the outer one (see
L<App::Greple::md::Blocks/LIMITATIONS>).  The module
joins the lines of the original text and changes nothing else.  Hard
line breaks (two spaces, a backslash or C<< <br> >> at the end of a
line) are kept, and so are the lines of display math between C<$$>
lines, and the break before a list marker, a
horizontal rule or a definition (C<: >).  The rows of a table are not
joined, also with C<table=0>; other lines with pipes are text.  Nor are those of
the simple, multiline and grid tables of pandoc.  A grid table, and the others with
C<table=0>, are shown as written.  When folding
is enabled, the joined lines are folded too.

With C<refill=breaks>, every line break in a paragraph is kept, as by the
renderers which show it as a line break, and no lines are joined: the
lines are only folded.  C<qiita> and C<zenn> are other names of it.

Front matter (see L</Front Matter>) is left as it is.

    greple -Mmd::config(refill=1) file.md
    greple -Mmd::config(refill=1,refill_parser=pandoc) file.md

=head2 Front Matter

Front matter at the top of the file is shown as a code block: the
body in C<meta_block> and the delimiter lines in C<meta_mark>, with
no other markup, and it is not folded or joined.  With C<highlight>,
the body is in the colors of YAML or TOML on the background of
C<code_block>, as the code of a fenced code block is (see
L</Syntax Highlight of Code>), since the colors of a highlighter are
hard to read on that of C<meta_block>; the delimiter lines stay in
C<meta_mark>.
TOML front matter is between C<+++> lines, and YAML front matter goes
from a C<---> line to a C<---> or C<...> line, as pandoc takes it (the
opening line is not followed by a blank line).

Front matter is not part of CommonMark.  pandoc and L<Markdown::Perl>
take YAML front matter as metadata, while libcmark reads it as a rule,
paragraphs and list items.  C<front_matter=0> takes the lines as
Markdown, as libcmark does.

=head2 Raw TeX

TeX written in the text, which pandoc takes by its extension C<raw_tex>,
is shown as it is written: its lines are not joined, its backslashes and
other marks stay, and the md module does not fold it.  It is found at the
start of a paragraph, with an indent of three spaces at most:

=over 4

=item *

an environment, from C<\begin{NAME}> to its C<\end{NAME}>

=item *

a command, to the line where its braces are closed, and the commands
right below it.  A command on one line with text after it, such as
C<\LaTeX{} is>, is a paragraph.

=back

It is not made into a table or a formula.  CommonMark has no raw TeX:
C<raw_tex=0> takes the lines as Markdown, as GitHub does.

=head2 Syntax Highlight of Code

The code in a fenced code block is shown in the colors of its
language, the first word after the opening fence, inside the
C<code_block> color.  The colors are those of a highlighter of
L<Text::ANSI::Highlight>: C<highlight=1> is its default, C<pandoc>,
and C<highlight=sourcehighlight> (C<gnu>) or C<highlight=skylighting>
(C<sky>) is the one of the name.  All the blocks of a file are given
to the highlighter at once, and each is colored by itself.

C<highlight=1> is C<pandoc> in the style C<haddock> in the light mode,
and in the style C<breezedark> in the dark mode.  The default style of
pandoc, C<pygments>, has yellow, which is hard to read on a light
background; C<highlight=pandoc> uses it.  A style of the highlighter
can be named after a colon (C<highlight=pandoc:haddock>), and a
highlighter which is named is as it is named in both modes.  The
background colors of a style are not used: the background is that of
the code block.

The language is also the first class in braces, as pandoc takes it
(C<```{.perl .numberLines}>).

A block which has parts is colored part by part, when
L<Text::ANSI::Highlight> has a module for it.  A block of
L<pandoc-embedz|https://github.com/tecolicom/pandoc-embedz>
(C<```embedz>, C<```{.embedz data=file.csv}>) has a configuration in
YAML, a template of Jinja2 and data: they are colored by their
languages, in the backgrounds of C<code_config>, C<code_block> and
C<code_data>, and the lines of C<---> between them have no color.
The lines of a part labelled I<NAME> by the module are in the color
C<code_I<NAME>>, and in C<code_block> when it is not defined.

A block is shown as it is when it has no language, when the
highlighter does not know the language, and when the module, the
highlighter or its command (C<pandoc>, C<source-highlight>,
C<skylighting>) is not installed.  C<highlight=0> turns it off.

=head2 OSC 8 Hyperlinks

Links are converted to clickable OSC 8 terminal hyperlinks in
supported terminals (iTerm2, Kitty, WezTerm, Ghostty, etc.).
Disable with:

    greple -Mmd::config(osc8=0) file.md

=head2 Settings of the User

The module runs B<ansifold> and B<ansicolumn> for folding and tables.
They are run as functions in the greple process, or as separate
processes with C<nofork=0>, and either way they do not read the rc
files of the user, F<~/.ansifoldrc> and F<~/.ansicolumnrc>: the
module puts their names in the environment variable
C<GETOPTEX_NO_USER_SETTINGS> (see L<Getopt::EX::Long>), so that the
output does not change by the settings made for them on the command
line.

=head1 COLOR LABELS

The following labels identify colorizable elements.  Use them
with C<--colormap> (C<--cm>) to customize colors or C<--show> to control
visibility.  Default values are shown as C<light / dark>.
Colors follow L<Term::ANSIColor::Concise> format.

=head2 Headings

    LABEL   LIGHT                    DARK
    h1      L25D/${base};E           L00D/${base};E
    h2      L25D/${base}+y20;E       L00D/${base}-y15;E
    h3      L25DN/${base}+y20        L00DN/${base}-y15
    h4      ${base}UD                ${base}UD
    h5      ${base}UD                ${base}UD
    h6      ${base}D                 ${base}D

=head2 Inline Formatting

    LABEL           LIGHT   DARK
    bold            D
    italic          I
    strike          X
    emphasis_mark   L18     L10
    bold_mark       -       -
    italic_mark     -       -
    strike_mark     -       -

Emphasis markers (C<**>, C<*>, C<__>, C<_>, C<~~>) are colored with
C<emphasis_mark>, separately from the content text.  C<bold_mark>,
C<italic_mark>, C<strike_mark> are undefined by default and fall back
to C<emphasis_mark>.  Define them via C<--cm> to override per type:

    greple -Mmd --cm emphasis_mark=R -- file.md    # all markers red
    greple -Mmd --cm bold_mark=G -- file.md        # bold markers green

C<*> and C<**> start and end emphasis as in CommonMark: a delimiter
next to a letter on one side and punctuation on the other does not
count, so C<L*=50, a*=68> is not italic.  In Japanese text this also
rejects C<日本語の*「強調」*です> and C<日本語の**強調。**です>, as the
commonmark and gfm readers of pandoc do.  With C<cjk_friendly=1>,
the rules of
L<markdown-cjk-friendly|https://github.com/tats-u/markdown-cjk-friendly>
are used instead, and these are emphasis.

=head2 Code

    LABEL        LIGHT              DARK
    code_mark    L20                L10
    code_tick    L15/L23            L15/L05
    code_info    ${base_name}=y70   L10
    code_block   /L24;E             /L03;E
    code_config  /#ECE9F7;E         /#1C1B24;E
    code_data    /#E3F1EA;E         /#181E1A;E
    code_inline  L00/L23            L25/L05
    meta_mark    L15/L10E           L10/L15E
    meta_block   L25/L12E           L00/L13E

Inline code backticks are displayed as C<`contentE<0xb4>> using
C<code_tick> color.  Multi-backtick delimiters are collapsed to a
single pair with optional surrounding spaces stripped (per CommonMark).
The open/close markers can be customized via C<tick_open>/C<tick_close>
config parameters.

C<code_config> and C<code_data> are the backgrounds of the
configuration and the data in a block of pandoc-embedz (see
L</Syntax Highlight of Code>).

C<meta_mark> and C<meta_block> color the delimiter lines and the
body of front matter (see L</Front Matter>), the delimiter lines in
the background of the file name and the body a little apart from it.
When they are set to empty, C<meta_block> falls back to C<code_block>,
and the delimiter lines are in C<code_mark> inside the color of the
body.

=head2 Block Elements

    LABEL            LIGHT / DARK
    blockquote       L20 / L10
    horizontal_rule  L15
    comment          ${base}+r60
    definition_mark  L20 / L10

C<definition_mark> colors the mark at the start of each definition
(C<:> or C<~>, indented by up to two spaces) of a definition list, not that of a caption of a table, as dim as the fence of a code block, so that the text of the
definition stands out.  A long definition is folded with its
continuation lines indented by the width of the mark and the spaces
after it.

=head2 Links

    LABEL          LIGHT / DARK
    link           I
    image          I
    image_link     I
    image_missing  RI
    link_mark      -       -

C<link_mark> colors the brackets (C<[>, C<]>) around link and image
text.  Undefined by default, falls back to C<emphasis_mark>.
The C<!> prefix for images uses the C<image> or C<image_link>
color.  An image whose file is not found, by a path relative to the
file being shown, is in the C<image_missing> color instead, for the
author to see; a URL and the standard input are not looked at.
Hide brackets with C<--cm 'link_mark=sub{""}'> (used by the
C<nomark> theme).

=head2 Notes

    LABEL          LIGHT / DARK
    message        R
    source_note    L10     L15
    attribute      L15     L10

A note is what the module tells about a part of the text, which is not
a part of the text itself.  It is put in a box of
L<ansicolumn(1)|App::ansicolumn>, of the border style of C<note.KIND>,
with where it comes from on its top; a long line is folded in the box,
and the box is kept in one pane, as an image is (C<intact=image>).

=over 4

=item error

A message from a command that the module runs, below the part it is
about, in a shadow box as wide as the fold width (or the terminal),
with the name of the command on its top, in the C<message> color.
The error of a block that L<App::Greple::md::expand> cannot expand is
shown in the same way, above the block, with its class on the top.
Only a command
that fails with something written to the standard error has one; a
command that is not installed has none, but one given by
C<mermaid_command> has C<not found>.  The message of B<mmdr>,
when a Mermaid diagram cannot be drawn, goes below the closing
fence, in place of the diagram:

    ```mermaid
    flowchat LR
      A --> B
    ```
    ┌─ mmdr ──────────────────────────────────────────────┐
    │ error: unknown or missing Mermaid diagram header    ▐▌
    └▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▟▌

=item source

What only the code of a diagram says, when the code is not shown
(C<diagram_source=0>): the caption in the attributes of pandoc
(C<{.mermaid caption="..."}>), and the title and the description for
accessibility of Mermaid (C<accTitle>, C<accDescr>), which are not
drawn in the image.  The note is put where the code was, with the
type of the diagram on its top, in a box as wide as the fold width
(or the terminal), as that of an error, in the C<source_note> color,
and the diagram below it.  A diagram that says nothing of this has
the type alone, on the top of an empty box, so that it is seen where
the code was (with the style C<none>, nothing).  The note stays where
the code was, so that it would tell where a diagram moved to another
page came from.  Kept in one pane (C<intact=image>), the note and the
image are kept each by itself, so that the image may go to the next
pane while the note stays.

    ```mermaid
    flowchart LR
      accTitle: The flow
      A --> B
    ```

is shown as

    ┌─ mermaid ───────────────────────────────────────────┐
    │ The flow                                            │
    └─────────────────────────────────────────────────────┘
              (the diagram)

=back

=head2 Line Breaks in Tables

    LABEL        LIGHT / DARK
    br_mark      -       -

C<br_mark> colors a C<< <br> >> which breaks a table cell into lines
(see B<--[no-]table>).  Undefined by default, falls back to
C<emphasis_mark>.  Hide it with C<--cm 'br_mark=sub{""}'> (used by
the C<nomark> theme): the line break is left, and the tag is not
shown.

=head1 SEE ALSO

=over 4

=item L<App::mdee>

Markdown viewer command with line folding, table formatting,
multi-column layout, and themes.  Uses this module for syntax
highlighting.

=item L<App::Greple>

General-purpose extensible grep tool that hosts this module.

=item L<Term::ANSIColor::Concise>

Concise ANSI color specification format used for color labels.

=item L<App::ansicolumn>

ANSI-aware column formatting used for table alignment.

=item L<App::ansifold>

ANSI-aware text folding used for line wrapping in list items.

=item L<App::Greple::md::widen>

A function for B<--begin>, for characters that terminals draw over two
columns.

=item L<App::Greple::md::Blocks>

Finds the paragraphs for C<refill=1> with L<CommonMark>,
L<Markdown::Perl> or L<pandoc|https://pandoc.org>.

=item L<Text::ANSI::Image>

Shows the images for C<image_types>, with the Unicode placeholders
of the kitty graphics protocol.  L<App::Greple::md::Image> finds
their files.

=item L<CommonMark Spec 0.31.2, Emphasis and strong emphasis|https://spec.commonmark.org/0.31.2/#emphasis-and-strong-emphasis>

The rules that C<*> and C<**> follow by default.

=item L<CommonMark CJK-friendly Amendments|https://github.com/tats-u/markdown-cjk-friendly/blob/main/specification.md>

The rules that C<cjk_friendly=1> follows.  The proposal comes from
L<commonmark-spec issue #650, Emphasis with CJK punctuation|https://github.com/commonmark/commonmark-spec/issues/650>,
open since 2020.

=back

=head1 AUTHOR

Kazumasa Utashiro

=head1 LICENSE

Copyright © 2025-2026 Kazumasa Utashiro.

This library is free software; you can redistribute it and/or modify
it under the same terms as Perl itself.

=cut

use URI::Escape;
use List::Util qw(min max);
use Text::ANSI::Fold qw($csi_re $osc_re ansi_fold ansi_unfold);
use Text::ANSI::Fold::Util qw(ansi_width);
use Getopt::EX::Config;
use Getopt::EX::Colormap;
use Getopt::EX::Func qw(parse_func);
use App::Greple::Common qw(FILELABEL);
use App::Greple::Regions qw(match_regions);
use App::Greple::md::Blocks qw(blocks parser);
use App::Greple::md::Image qw(local_path);
use App::Greple::md::Mermaid qw(diagram_files);
use Text::ANSI::Image;

my @color_labels = qw(
    code_mark code_tick code_info code_block code_inline
    code_config code_template code_data
    meta_mark meta_block
    comment link image image_link image_missing message source_note attribute
    h1 h2 h3 h4 h5 h6
    bold italic strike emphasis_mark
    bold_mark italic_mark strike_mark link_mark br_mark definition_mark
    blockquote horizontal_rule
);

my $config = Getopt::EX::Config->new(
    mode            => '',       # light / dark
    osc8            => 1,        # OSC 8 hyperlinks
    base_color      => '',       # override base color
    colorize        => 1,        # syntax highlighting
    fold            => 0,        # text folding
    refill          => 0,        # join the lines of paragraphs: commonmark, breaks
    refill_parser   => '',       # cmark (CommonMark module), mdperl (Markdown::Perl) or pandoc; '' = whichever is there
    raw_tex         => 1,        # raw TeX is shown as it is written
    pandoc_table    => 'all',    # tables of pandoc: all, none, or simple, multiline, grid, colon separated
    front_matter    => 1,        # front matter (+++ TOML, --- YAML) at the top is a code block
    fold_width      => 80,       # fold width
    fold_runin      => 4,        # run-in width in folded lines (ansifold default)
    fold_runout     => 4,        # run-out width in folded lines (ansifold default)
    fold_boundary   => 'word',   # where a folded line may be broken
    table           => 1,        # table formatting
    table_trim      => 1,        # trim cell content whitespace
    table_width     => 0,        # table width; wrap over-wide cells (0 = off)
    table_cell      => '',       # per-column widths for ansicolumn --cell (colon separated)
    table_wrap_mark => '',       # mark for continuation lines of wrapped cells
    table_cell_mark => '',       # mark for the first line of cells in wrapped columns
    table_runin     => 2,        # run-in width in wrapped cells
    table_runout    => 2,        # run-out width in wrapped cells
    table_boundary  => 'word',   # fold boundary in wrapped cells
    table_linebreak => 'all',    # line break (kinsoku) mode in wrapped cells
    intact          => '',       # parts kept intact by ansicolumn --intact (table, image)
    keep            => { table => 'head', "heading-with" => 0, "item-with" => 0 },  # what is kept in one pane, per type of block
    note            => { error => "shadow-box", source => "box" },  # border style of the notes, per kind
    image_types     => '',       # types of images shown, colon separated (png:jpeg:gif:svg)
    image_rows      => 0,        # rows that an image may take (0: those of the terminal but four)
    pane_height     => 0,        # lines of a pane with its border (0: those of the terminal but one)
    image_term      => '',       # size of the terminal, COLSxROWS:WxH (default: of /dev/tty)
    image_tty       => '',       # where the data of the images goes (default: /dev/tty)
    image_osc       => 0,        # tell the file of each image in its rows, for ansi2pdf
    image_resend    => '',       # file for the sequences which send the images again by their files
    image_tmux      => 0,        # 1: in tmux, the data of the images goes through it; file: the paths
    image_inline    => '',       # file, data or rows: the images in the text, which send them whenever shown
    image_width     => '90%',    # the most columns of an image: N% of the width, or N
    image_align     => 'center', # where an image is put: left or center
    image_room      => 0,        # columns free at the right of the fold width, for centering
    plot_image      => '',       # image of docker which draws the graphs of expand (default: see App::Greple::md::Plot)
    plot_local      => 0,        # draw them here, without docker: only in a container
    mermaid_command => '',       # command which draws Mermaid diagrams (default: mmdc, or mmdr when only that is found)
    mermaid_theme   => '',       # theme of Mermaid (default: dark in the dark mode, or default)
    mermaid_background => '',    # background of the diagrams, a color of CSS (default: #0d1117 in the dark mode, or white)
    mermaid_scale   => 0,        # scale of the diagrams (default: 1.5)
    diagram_source  => 1,        # 0: the code of a diagram drawn is not shown
    image_source    => 1,        # 0: the line of an image shown is not shown
    omit            => '',       # what is left out of the text, colon separated (comment, front_matter, escape, attribute)
    rule            => 1,        # box-drawing characters for tables
    table_style     => 'lattice', # lattice (or pipe): column separators; 3line, simple: spaces and rules only
    table_gap       => 'auto',   # columns from a cell to the mark place of the next column
    nofork          => 1,        # use nofork+raw for code ref calls
    highlight       => 1,        # syntax highlight of fenced code: 1, the name of a highlighter, or 0
    heading_markup  => 0,        # inline formatting in headings
    cjk_friendly    => 0,        # markdown-cjk-friendly rules for * and ** emphasis
    tick_open       => '`',      # inline code open marker
    tick_close      => "\x{b4}", # inline code close marker (´)
    hashed          => { h1 => 0, h2 => 0, h3 => 0, h4 => 0, h5 => 0, h6 => 0 },
    (map { $_ => undef } @color_labels),  # color labels (undef = not set)
);

#
# Color definitions
#

my %base_color = (
    light => '<RoyalBlue>=y25',
    dark  => '<RoyalBlue>=y80',
);

my %default_colors = (
    code_mark       => 'L20',
    code_tick       => 'L15/L23',
    code_info       => '${base_name}=y70',
    code_block      => '/L24;E',
    code_config     => '/#ECE9F7;E',
    code_data       => '/#E3F1EA;E',
    code_inline     => 'L00/L23',
    meta_mark       => 'L15/L10E',
    meta_block      => 'L25/L12E',
    comment         => '${base}+r60',
    link            => 'I',
    image           => 'I',
    image_link      => 'I',
    image_missing   => 'RI',
    message         => 'R',
    source_note     => q(L10),
    attribute       => q(L15),
    h1              => 'L25D/${base};E',
    h2              => 'L25D/${base}+y20;E',
    h3              => 'L25DN/${base}+y20',
    h4              => '${base}UD',
    h5              => '${base}UD',
    h6              => '${base}D',
    bold            => 'D',
    italic          => 'I',
    strike          => 'X',
    emphasis_mark   => 'L18',
    definition_mark => 'L20',
    blockquote      => 'L20',        # as dim as the fence of a code block
    horizontal_rule => 'L15',
);

my %dark_overrides = (
    code_mark       => 'L10',
    code_tick       => 'L15/L05',
    code_info       => 'L10',
    code_block      => '/L03;E',
    code_config     => '/#1C1B24;E',
    code_data       => '/#181E1A;E',
    code_inline     => 'L25/L05',
    meta_mark       => 'L10/L15E',
    meta_block      => 'L00/L13E',
    h1              => 'L00D/${base};E',
    h2              => 'L00D/${base}-y15;E',
    h3              => 'L00DN/${base}-y15',
    h4              => '${base}UD',
    h5              => '${base}UD',
    h6              => '${base}D',
    emphasis_mark   => 'L10',
    definition_mark => 'L10',
    source_note     => q(L15),
    attribute       => q(L10),
    blockquote      => 'L10',
);

sub default_theme {
    my $mode = shift // 'light';
    my %colors = %default_colors;
    if ($mode eq 'dark') {
        @colors{keys %dark_overrides} = values %dark_overrides;
    }
    $colors{base} = $base_color{$mode};
    if (defined wantarray) {
        %colors;
    } else {
        # Print as bash array assignments: theme_MODE[key]='value'
        for my $key (sort keys %colors) {
            (my $val = $colors{$key}) =~ s/'/'\\''/g;
            printf "theme_%s[%s]='%s'\n", $mode, $key, $val;
        }
    }
}

my $cm;
my @opt_cm;
my @opt_begin;
my %show;

sub finalize {
    my($mod, $argv) = @_;
    no_user_settings(qw(ansicolumn ansifold));
    $config->deal_with($argv,
                       "mode|m=s", "base_color|B=s",
                       "colorize!", "nofork!", "fold!", "refill:s", "no-refill" => sub { $config->{refill} = 0 }, "refill_parser=s", "front_matter!", "fold_width=i", "fold_runin=i", "fold_runout=i", "fold_boundary=s",
                       "table!", "table_trim!",
                       "table_width=i", "table_cell=s", "table_wrap_mark=s", "table_cell_mark=s", "rule!", "table_style=s", "table_gap=s",
                       "table_runin=i", "table_runout=i", "table_boundary=s", "table_linebreak=s", "intact=s", "keep=s%", "note=s%", "image_types=s", "image_rows=i", "pane_height=i", "image_term=s", "image_tty=s", "image_osc=i", "image_resend=s", "image_inline=s", "image_tmux=s", "image_width=s", "image_align=s", "image_room=i", "plot_image=s", "plot_local!", "mermaid_command=s", "mermaid_theme=s", "mermaid_background=s", "mermaid_scale=f", "diagram_source=s", "image_source=s", "omit=s", "pandoc_table=s",
                       "heading_markup|hm:s", "cjk_friendly!", "tick_open=s", "tick_close=s",
                       "hashed=s%",
                       "colormap|cm=s" => \@opt_cm,
                       "begin=s" => \@opt_begin,
                       "show=s%" => \%show);
    for (split /:/, $config->{omit}) {
        /^(?:comment|front_matter|escape|attribute)$/
            or die "omit: comment, front_matter, escape or attribute expected: $_\n";
    }
    for (split /:/, $config->{pandoc_table}) {
        /^(?:all|none|simple|multiline|grid|[01])$/
            or die "pandoc_table: all, none, simple, multiline or grid expected: $_\n";
    }
    $config->{table_gap} =~ /^(?:auto|[0-9]+)$/
        or die "table_gap: auto or a number expected: $config->{table_gap}\n";
    {
        no warnings 'once';
        $App::Greple::md::Plot::IMAGE = $config->{plot_image};
        $App::Greple::md::Plot::LOCAL = $config->{plot_local};
    }
    $config->{refill} = refill_mode($config->{refill});
    # --hm with no argument gives "": treat as "all"
    my $hm = $config->{heading_markup};
    if (defined $hm && $hm eq '') {
        $config->{heading_markup} = 'all';
    }
    if (my $w = $config->{fold_width}) {
        $config->{fold_boundary} =~ /^(?:word|space|none)$/
            or die "fold_boundary: word, space or none expected: $config->{fold_boundary}\n";
        my $fold = join ' ', '--fold-by', $w, @{$config}{qw(fold_runin fold_runout fold_boundary)};
        $mod->setopt('--fold', $fold);
        if ($config->{fold}) {
            my @default = $mod->default;
            $mod->setopt('default', @default, $fold);
        }
    }
}

# ansicolumn and ansifold are called as functions in this process
# (Command::Run), or as separate processes by the tee module in fork
# mode.  Either way they must not read the rc files of the user, so
# their names go into GETOPTEX_NO_USER_SETTINGS (Getopt::EX >= 3.05),
# which Getopt::EX::Long reads when the program first runs.  Names
# already there are kept, and 1 or * (all programs) is left as it is.
sub no_user_settings {
    my @names = @_;
    my $env = $ENV{GETOPTEX_NO_USER_SETTINGS} // '';
    return if $env eq '1' or $env eq '*';
    my %have = map { $_ => 1 } split /[\s,]+/, $env;
    $ENV{GETOPTEX_NO_USER_SETTINGS} =
	join ' ', grep { length } $env, grep { !$have{$_}++ } @names;
}

sub setup_colors {
    my $mode = $config->{mode} || 'light';
    my %colors = %default_colors;
    if ($mode eq 'dark') {
        @colors{keys %dark_overrides} = values %dark_overrides;
    }
    # Determine base color
    my $base = $config->{base_color};
    if ($base) {
        # Color names get automatic luminance adjustment
        $base = "<$base>" . ($mode eq 'dark' ? '=y80' : '=y25')
            if $base =~ /^[A-Za-z]\w*$/;
    } else {
        $base = $base_color{$mode} || $base_color{light};
    }
    # Override with config params (e.g., config(h1=RD))
    for my $key (@color_labels) {
        my $val = $config->{$key};
        if (defined $val) {
            $colors{$key} = $val;
        }
    }
    # ${base_name}: color without luminance (e.g., '<RoyalBlue>')
    (my $base_name = $base) =~ s/=y\d+$//;
    # Expand placeholders
    for my $key (keys %colors) {
        $colors{$key} =~ s/\$\{base_name\}/$base_name/g;
        $colors{$key} =~ s/\$\{base\}/$base/g;
    }
    # Handle + prefix: prepend current color value before load_params
    # (load_params' built-in + doesn't work correctly with sub{...})
    my @final_cm;
    for my $entry (@opt_cm) {
        my $expanded = $entry =~ s/\$\{base_name\}/$base_name/gr
                              =~ s/\$\{base\}/$base/gr;
        if ($expanded =~ /^(\w+)=\+(.*)/) {
            my ($label, $append) = ($1, $2);
            my $current = $colors{$label} // '';
            push @final_cm, "$label=$current$append";
        } else {
            push @final_cm, $expanded;
        }
    }

    $cm = Getopt::EX::Colormap->new(
        HASH => \%colors,
        NEWLABEL => 1,
    );
    $cm->load_params(@final_cm);
}

sub active {
    my $label = shift;
    return 0 if exists $show{$label} && !$show{$label};
    return 1 unless exists $cm->{HASH}{$label};
    $cm->{HASH}{$label} ne '';
}

#
# Apply color by label
#

sub md_color {
    my($label, $text) = @_;
    $cm->color($label, $text);
}

sub defined_color {
    my $label = shift;
    exists $cm->{HASH}{$label} && $cm->{HASH}{$label} ne '';
}

# The color of $label, or of $fallback when $label is not defined
sub fallback_color {
    my($label, $fallback, $text) = @_;
    $label = $fallback unless defined_color($label);
    md_color($label, $text);
}

sub mark_color {
    my($type, $text) = @_;
    my $label = "${type}_mark";
    $label = 'emphasis_mark' unless exists $cm->{HASH}{$label}
                                 && $cm->{HASH}{$label} ne '';
    md_color($label, $text);
}

#
# Protection mechanism
#
# SGR 256 placeholders protect processed regions (inline code,
# comments, links) from being matched by later patterns.
#

my @protected;
my($PS, $PE) = ("\e[256m", "\e[m");     # protect start/end markers
my $PR = qr/\e\[256m(\d+)\e\[m/;       # protect restore pattern

# An escaped pipe without its backslash, until the tables are formatted
# (SGR 257, no color either), and the pattern of a pipe between cells
my $PIPE_MARK    = "\e[257m|\e[m";
my $ESCAPED_PIPE = qr/\e\[257m\|\e\[m/;
# A row of a table to be formatted, found by find_blocks(): the mark is
# between the indent, the quote markers and the list marker, which stay,
# and the row, written with a pipe at each end; the number is that of the
# table (SGR 258, no color either).
my $ROW_MARK = qr/\e\[258m(\d+)\e\[m/;
my $SGR_SEQ = qr/\e\[[\d;:]*[mK]/;
sub row_mark { "\e[258m$_[0]\e[m" }
# At the start of each line of a table shown as written (SGR 260)
my $TEXT_MARK = "\e[260m";
# The same for raw TeX (SGR 261)
my $TEX_MARK = "\e[261m";
# In the info string of the code block of an error, which expand puts
# below a block (SGR 262)
our $ERROR_MARK = "\e[262m";
# A backslash which omit_escapes() is not to take (SGR 259)
my $BACKSLASH = "\e[259m";
my $PIPE         = '(?<!\\\\)(?<!\e\[257m)\|';
my($OS, $OE) = ("\e]8;;", "\e\\");      # OSC 8 start/end markers
my $HEADING_MARK = "\e]2674;need\e\\";  # replaced by keep_needs()
my $ITEM_MARK    = "\e]2674;item\e\\";  # the same, for a list item

sub protect {
    my $text = shift;
    push @protected, $text;
    $PS . $#protected . $PE;
}

sub restore {
    my $s = shift;
    1 while $s =~ s{$PR}{$protected[$1] // die "restore failed: index $1"}ge;
    $s;
}

#
# OSC 8 hyperlink generation
#

sub osc8 {
    return $_[1] unless $config->{osc8};
    my($url, $text) = @_;
    my $escaped = uri_escape_utf8($url, "^\\x20-\\x7e");
    "${OS}${escaped}${OE}${text}${OS}${OE}";
}

#
# Link text inner pattern: backtick spans, backslash escapes, normal chars
#

my $LT = qr/(?:`[^`\n]*+`|\\.|[^`\\\n\]]++)+/;

# The attributes of pandoc: {#id .class key="value"}, {-}
my $ATTRIBUTES = do {
    my $one = qr/(?:-|[#.][^\s{}"'=]++|[\w:.-]++=(?:"[^"\n]*+"|'[^'\n]*+'|[^\s{}"']++))/;
    qr/\{\h*+$one(?:\h++$one)*+\h*+\}/;
};

# Code span pattern (both single and multi-backtick).
# Captures: _bt (backtick delimiter), _content (code body).
# Used directly in inline_code step and as basis for $SKIP_CODE.
my $CODE = qr{(?x)
    (?<_bt> `++ )               # opening backtick(s)
    (?<_content>
        (?: (?! \g{_bt} ) . )+? # content (not containing same-length backticks)
    )
    \g{_bt}                     # closing backtick(s) matching opener
};

# Skip code spans in link/image patterns.
# Used as the first alternative in s{$SKIP_CODE|<link pattern>}{...}ge
# so that code spans are matched and skipped, preventing link/image
# patterns from matching inside them.
my $SKIP_CODE = qr{$CODE (*SKIP)(*FAIL)}x;

# Delimiters of * and ** emphasis (CommonMark 0.31.2, 6.2): an opener
# must be left-flanking and a closer right-flanking, so that
# "L*=50, a*=68" is not italic.  Punctuation is Unicode punctuation and
# symbols.  An opener after $tight (neither a space nor punctuation)
# cannot have punctuation after it, and a closer before $tight cannot
# have punctuation before it.
#
# With cjk_friendly=1 the amendments of markdown-cjk-friendly apply:
# CJK punctuation does not count, and a CJK character is as good as a
# space on the other side, so that "日本語の*「強調」*です" is italic.
# See CLAUDE.md.
my $EMOJI = eval q{ qr/\p{Emoji_Presentation}/ } // qr/(?!)/;  # not in old perl
my $CJK   = qr/(?:(?!$EMOJI)[\p{EA=W}\p{EA=F}\p{EA=H}]|\p{Hangul})/;

sub flanking {
    my $d = quotemeta shift;
    my($punct, $tight) = $config->{cjk_friendly}
        ? (qr/(?!$CJK)[\p{P}\p{S}]/, qr/(?!$CJK)[^\s\p{P}\p{S}]/)
        : (qr/[\p{P}\p{S}]/,         qr/[^\s\p{P}\p{S}]/);
    # A link or a code span is a protect() placeholder by now; its
    # ends stand for the punctuation that delimits it in the text.
    my($ps, $pe) = (qr/\e\[256m/, qr/\e\[m/);
    (qr/(?:(?<!$tight)|(?<=$pe)|(?!$d(?:$punct|$ps)))$d(?=\S)/,
     qr/(?<=\S)(?:(?<!$punct)(?<!$pe)|(?!$d(?!$ps)$tight))$d/);
}

#
# colorize() - the main function
#
# Receives entire file content in $_ (--begin with -G --filter).
# Processes all patterns with multiline regexes.
#

#
# Pipeline step class
#

package App::Greple::md::Step {
    sub new {
        my($class, %args) = @_;
        bless \%args, $class;
    }
    sub label  { $_[0]->{label} }
    sub active { !$_[0]->{label} || App::Greple::md::active($_[0]->{label}) }
    sub run    { $_[0]->{code}->() }
}

sub Step {
    my $code = pop;
    my $label = shift;
    App::Greple::md::Step->new(label => $label, code => $code);
}

#
# Pipeline steps: Step(sub{}) = always active, Step(label => sub{}) = controllable
#

# the file being shown, for the paths of its images (begin)
our $current_file;

# The object which makes the rows of images of the types, and sends
# their data to the terminal by flush
sub image_object {
    my $types = shift;
    Text::ANSI::Image->new(
        method => 'kitty',
        types  => $types,
        term   => $config->{image_term},
        tty    => $config->{image_tty} || '/dev/tty',
        osc    => $config->{image_osc},
        $config->{image_resend} ? (resend => $config->{image_resend}) : (),
        $config->{image_tmux} ? (tmux => $config->{image_tmux}) : (),
        $config->{image_inline} ? (inline => $config->{image_inline}) : (),
        # the files made for them (the slices of rows, and PNGs of
        # others) are kept in the cache of the diagrams
        $config->{image_inline} || $config->{image_tmux} ? (cache => scalar App::Greple::md::Mermaid::cache_dir()) : (),
    );
}

# The number of lines from the headings right above an image to it, for
# the end of the text before the image: the headings, the empty lines
# and a line of an HTML tag around the image.  0 when the headings are
# not kept with it.
sub heading_lines {
    my $text = shift;
    $config->{keep}{"heading-with"} and intact('image') or return 0;
    $text =~ /^((?: {0,3}\#{1,6}(?:\h[^\n]*)?\n(?:\h*\n)*)++(?:\h*<[^>\n]*>\h*\n)?)\z/m
        or return 0;
    $1 =~ tr/\n//;
}

# The most rows of an image, with the lines above it which are kept in
# the same pane.  Without them it is left to Text::ANSI::Image, or given
# by image_rows, when the pane is as high as the terminal.  MARGIN is
# the borders, the line of the image and the prompt of the pager, which
# is not in pane_height.
sub image_rows {
    my($img, $above) = @_;
    my $rows = $config->{image_rows};
    my $pane = $config->{pane_height};
    my $height = $pane ? $pane + 1 : $above ? ($img->terminal)[1] : 0
        or return $rows;
    my $most = $height - $Text::ANSI::Image::MARGIN;
    my $room = $most - ($above || 0);
    # no room below the headings: they are not kept with it
    $room = $most if $room < 1;
    return $pane ? 1 : $rows if $room < 1;
    min($room, $rows || $room);
}

# The most columns that an image takes (image_width): a percentage of
# the width (the fold width, or that of the terminal), or a number of
# columns, not more than the width.  A large image filling the width
# looks cramped by the text; a small one is not made larger.
sub image_width {
    my($img, $width) = @_;
    my $spec = $config->{image_width} // '';
    $width ||= ($img->terminal)[0] or return 0;
    $spec =~ /^(\d+(?:\.\d+)?)%\z/ and return int($width * $1 / 100) || 1;
    $spec =~ /^[1-9]\d*\z/ and return min($spec, $width);
    die "image_width: a percentage or a number of columns expected: $spec\n";
}

# The rows of an image, put in the middle of the width (the fold width,
# or that of the terminal) with image_align=center.  An image is as
# wide as the placeholders of a row.
sub align_rows {
    my($img, $width, @rows) = @_;
    my $align = $config->{image_align} || 'center';
    $align =~ /^(?:left|center)$/
        or die "image_align: left or center expected: $align\n";
    @rows and $align eq 'center' or return @rows;
    # the room at the right of the fold width, which mdee leaves for
    # the run-in, is free of text: the image is centered over it too
    $width = $width ? $width + ($config->{image_room} || 0) : ($img->terminal)[0] or return @rows;
    my $cols = () = $rows[0] =~ /\x{10EEEE}/g;
    my $pad = ' ' x (($width - $cols) / 2);
    map { $pad . $_ } @rows;
}

# The directory of the file being shown, where the paths of its images
# start
sub image_dir {
    defined $current_file && $current_file =~ m{^(.*)/} ? $1 : ".";
}

# An image whose file, a path in the Markdown text, is not found, for
# the author to see: a URL is not looked at, and nor is the text from
# the standard input, which has no directory.  A path with %XX is
# found in either form.
sub missing_image {
    my $url = shift;
    defined $current_file and $current_file ne '-' or return 0;
    $url =~ m{^(?:[a-z][a-z0-9+.-]*:|#)}i and return 0;
    $url =~ s/[?#].*//s;
    length $url or return 0;
    my $path = local_path($url, image_dir()) // return 0;
    not (-e $path or -e ($path =~ s/%([0-9A-Fa-f]{2})/chr hex $1/ger));
}

# The color of the image of the URL: image_missing when its file is
# not found
sub image_color {
    my($label, $url, $text) = @_;
    md_color(missing_image($url) ? 'image_missing' : $label, $text);
}

# The lines of a box drawn by ansicolumn around the lines given, which
# are folded in it:
#
#   border  the border style of ansicolumn (default: box)
#   label   a label on the top border, at the left
#   color   a color label of the module, for the whole box
#   width   the width, the margins included (default: the terminal)
#   fill    1: as wide as the width; 0: as the longest line, in the
#           width
#   margin  columns left out of the box at the left and the right;
#           spaces are put at the left
sub box_lines {
    my($lines, %opt) = @_;
    my @text = map { (ansi_fold($_, -1, expand => 1))[0] } @$lines;    # tabs
    my $margin = $opt{margin} // 0;
    my $width = ($opt{width} || (image_object(['png'])->terminal)[0] || 80) - 2 * $margin;
    my $label = $opt{label} // '';
    my $border = $opt{border} || 'box';
    my @border = ('--border', "--border-style=$border",
                  $border eq 'none' ? '--inset=0' : ());    # no border, no margin
    # what the border and the margin take, and what is left of the width
    my($span) = call_ansicolumn('', '-S', $width, @border, '--ask-geometry') =~ / span=(\d+)/;
    my $frame = $width - ($span // $width);
    my $long = List::Util::max(map { ansi_width($_) } $label, @text);
    my $box = call_ansicolumn(join('', map { "$_\n" } @text),
        '-C1', '-S', $opt{fill} ? $width : List::Util::min($long + $frame, $width), @border,
        # Folded as a document only when a line does not fit, because
        # the document mode folds before the end; at spaces, so that a
        # word in quotes stays whole.
        $long + $frame > $width ? ('--document', '--boundary=space') : (),
        length $label ? ('--label', "NW=$label") : ());
    my $pad = ' ' x $margin;
    map { $pad . ($opt{color} ? md_color($opt{color}, $_) : $_) } split /\n/, $box;
}

# Notes: the meta information of a block, which is not a part of the
# text, in a box of the style of note.KIND, with where it comes from on
# its top, as wide as the width (the fold width, or that of the
# terminal).  The kinds, with their color labels:
#   error   what a command said when it could not draw a block, with
#           the name of the command on the top
#   source  what the source of a block drawn says only there, in place
#           of the source that is not shown (diagram_source=0), with
#           the type of the block on the top
our %NOTE_COLOR = (
    error  => 'message',
    source => 'source_note',
);

sub note_lines {
    my($kind, $width, $label, @lines) = @_;
    my $color = $NOTE_COLOR{$kind} or die "note: unknown kind: $kind\n";
    return if not @lines and not length $label;
    # with nothing to say, the label alone, on the top and the bottom
    # of a box with no lines between them (drawn with a line, which is
    # left out: ansicolumn leaves out a blank one)
    my @box = box_lines(@lines ? \@lines : ['x'],
        border => $config->{note}{$kind},
        label  => length $label ? " $label " : '',
        color  => $color, width => $width, fill => 1);
    return @box if @lines;
    @box > 2 ? @box[0, -1] : ();
}

# What the source of a diagram says only there, for the note in place
# of it: the caption in the attributes of pandoc ({.mermaid
# caption="..."}), and what the module of the type of the diagram finds
# in the code (accTitle and accDescr of Mermaid), without repeats
sub source_lines {
    my($info, $code) = @_;
    my @lines;
    if ($info =~ /^\h*\{(?<attr>[^}]*)\}\h*$/) {
        push @lines, $+{v} // $+{w}
            if $+{attr} =~ /(?<![\w-])caption\h*=\h*(?:"(?<v>[^"]*)"|'(?<w>[^']*)')/;
    }
    push @lines, App::Greple::md::Mermaid::caption($code);
    my %seen;
    grep { /\S/ and not $seen{$_}++ } @lines;
}

# The lines joined by refill() below the rows of an image go down by
# the rows: [ the line above the rows, the number of rows ], ...
sub shift_refill_lines {
    my @added = @_;
    for my $r (@App::Greple::md::refill_lines) {
        my $shift = 0;
        $_->[0] < $r->[0] and $shift += $_->[1] for @added;
        $_ += $shift for @$r;
    }
}

# Before an opening _: not a word character nor a backslash, as
# CommonMark has it, or the end of a sequence of color (\e[m, \e[K),
# which a span colored before (bold, code) ends with: the mark (** or a
# backtick) before it is punctuation, not a part of a word.
my $US_OPEN = qr/(?:(?<![\\\w])|(?<=\e\[[mK]))/;

my %colorize = (

    front_matter => Step(sub {
        my $front = front_matter($_) // return;
        my($open, @body) = split /(?<=\n)/, $front;
        my $close = pop @body;
        chomp $open;
        my $block = sub { fallback_color('meta_block', 'code_block', $_[0]) };
        # A delimiter line is in meta_mark alone when it is defined, and
        # otherwise in code_mark inside the block color, so that the
        # background of the block runs over it
        my $mark = defined_color('meta_mark')
            ? sub { md_color('meta_mark', $_[0]) }
            : sub { $block->(md_color('code_mark', $_[0])) };
        # The body in the colors of its language, YAML between --- lines
        # and TOML between +++ lines (highlight), on the background of
        # code_block, as the code of a fenced code block is: the colors
        # of a highlighter are hard to read on that of meta_block, which
        # is for plain text.  The delimiter lines stay as they are.
        my $body_color = $block;
        if ($config->{highlight} and @body) {
            my $body = join '', @body;
            my($colored) = highlight_code([ $open =~ /^\+/ ? 'toml' : 'yaml', $body ]);
            # only when it is colored: a highlighter may give it back as it is
            if (defined $colored and $colored ne $body
                and ($colored =~ tr/\n//) == ($body =~ tr/\n//)) {
                @body = split /(?<=\n)/, $colored;
                $body_color = sub { md_color('code_block', $_[0]) };
            }
        }
        substr($_, 0, length $front) = protect(join '',
            $mark->($open), "\n",
            (map { $body_color->($_) } @body),
            $mark->($close));
    }),

    code_blocks => Step(sub {
        # closing fence: the same character, at least as long (CommonMark)
        my $block = qr{^( {0,3})((`|~)\3{2,})(.*)\n((?s:.*?))^( {0,3})(\2\3*)(\h*)$}m;
        # the code of all the blocks, in the colors of their languages
        my @highlight;
        if ($config->{highlight}) {
            my @code;
            while (/$block/g) {
                my($info, $body) = ($4, $5);
                push @code, [ $info, $body ];
            }
            @highlight = highlight_code(@code);
        }
        # the images of the Mermaid diagrams (image_types has mermaid),
        # all drawn at once
        my(@diagram, @error, $img, @added, $diagram);
        if (listed(image_types => 'mermaid')) {
            # A block of mermaid, by the info string "mermaid", or by
            # the class .mermaid in the attributes of pandoc
            # ({.mermaid caption="..." #fig:x}, as pandoc-plot takes
            # it), not inside an HTML comment, which the
            # comments step takes later.  The comments are looked for
            # as that step sees them, with the code blocks out of the
            # way: a <!-- inside a code block starts no comment.
            my @comment;
            my $text = s{$block}{ ' ' x length ${^MATCH} }gepr;
            while ($text =~ /^<!--(?![->])(?s:.*?)-->/mg) {
                push @comment, [ $-[0], $+[0] ];
            }
            $diagram = sub {
                my($info, $pos) = @_;
                # the values in quotes are out of the way of the class
                ($info =~ /^\h*mermaid(?:\h|$)/i
                 or $info =~ s/"[^"]*"|'[^']*'//gr
                    =~ /^\h*\{[^}]*(?<![\w-])\.mermaid(?![\w-])[^}]*\}\h*$/i)
                    and not grep { $_->[0] <= $pos and $pos < $_->[1] } @comment;
            };
            my @code;
            while (/$block/g) {
                my($info, $body, $pos) = ($4, $5, $-[0]);
                push @code, $body if $diagram->($info, $pos);
            }
            if (@code) {
                @diagram = diagram_files(
                    codes   => \@code,
                    command => $config->{mermaid_command},
                    # as GitHub shows them: the default theme on white,
                    # and the dark theme on its dark background
                    theme   => $config->{mermaid_theme}
                        || (($config->{mode} // '') eq 'dark' ? 'dark' : 'default'),
                    background => $config->{mermaid_background}
                        || (($config->{mode} // '') eq 'dark' ? '#0d1117' : 'white'),
                    scale   => $config->{mermaid_scale},
                    errors  => \@error,
                );
                $img = image_object(['png']) if grep { defined } @diagram;
            }
        }
        my $width = $config->{fold} ? $config->{fold_width} : 0;
        s{$block}{
            my($oi, $fence, $lang, $body, $ci, $close, $trail) = ($1, $2, $4, $5, $6, $7, $8);
            # the place of the block, before any other match is made
            my($start, $end) = ($-[0], $+[0]);
            # the rows of the image of a diagram go below the closing fence
            # or what the command said when it could not draw it
            my(@rows, @message);
            if (@diagram and $diagram->($lang, $start)) {
                my $file = shift @diagram;
                my $error = shift @error;
                @rows = $img->rows($file, width => image_width($img, $width), rows => image_rows($img))
                    if $img and $file;
                @rows = align_rows($img, $width, @rows);
                @message = note_lines(error => $width, @$error) if $error and not @rows;
            }
            # the line of the closing fence, in the text before protect(),
            # for the lines joined by refill() below it
            # An error of expand: the note alone, in place of its block
            my $failed = $lang =~ s/^\h*\Q$ERROR_MARK\E//;
            my $at = (@rows || @message || $failed) && @App::Greple::md::refill_lines
                ? restore(substr($_, 0, $end)) =~ tr/\n// + 1 : 0;
            # the highlighted code of each block, in order, used or not
            my $highlighted = shift @highlight;
            my $result;
            if ($failed) {
                my($note, $lines) = image_lines(map { "$oi$_" }
                    note_lines(error => $width && $width - length $oi,
                               $lang =~ s/\h+error\h*$//r,
                               map { s/^\Q$oi\E//r } split /\n/, $body));
                push @added, [ $at, $lines - ($body =~ tr/\n//) - 2 ];
                $result = $note;
            } elsif (@rows and not $config->{diagram_source}) {
                # with diagram_source=0, the block of a diagram drawn is
                # replaced by the note of what only its source says, and
                # nothing else changes; the code of a diagram that
                # cannot be drawn is shown all the same.
                my($note, $lines) = image_lines(
                    note_lines(source => $width, "mermaid", source_lines($lang, $body)));
                # in place of the fences and the code
                push @added, [ $at, $lines - ($body =~ tr/\n//) - 2 ];
                $result = $note;
            } else {
                my @label = $config->{highlight} ? code_labels($lang, $body) : ();
                $body = $highlighted // $body;
                $result = md_color('code_mark', "$oi$fence");
                $result .= md_color('code_info', $lang) if length($lang);
                $result .= "\n";
                if (length($body)) {
                    $result .= join '', map {
                        my $label = shift @label;
                        !defined $label ? md_color('code_block', $_)
                            : $label eq '' ? $_
                            : fallback_color("code_$label", 'code_block', $_);
                    } split /(?<=\n)/, $body;
                }
                $result .= md_color('code_mark', "$ci$close") . $trail;
            }
            # the rows, or the lines of the message in place of them
            if (my @below = @rows ? @rows : @message) {
                # They start on the next line, below the block or the
                # note, so that a closing fence stays a line of its own,
                # which ends the code block for the --exclude of
                # --fold-by.
                my($below, $lines) = image_lines(@below);
                push @added, [ $at, $lines ];
                join "\n", map { protect($_) } grep { length } $result, $below;
            } else {
                protect($result)
            }
        }mge;
        $img->flush if $img;
        shift_refill_lines(@added);
    }),

    # as written: a mark hidden would put the columns out of line
    text_tables => Step(sub {
        s/^(?:\Q$TEXT_MARK\E|\Q$TEX_MARK\E)\K(.+)/protect($1)/gme;
    }),

    comments => Step(sub {
        omit_comments() if omit('comment');
        s/(^<!--(?![->])(?s:.*?)-->)/protect(md_color('comment', $1))/mge;
    }),

    image_links => Step(sub {
        s{$SKIP_CODE|\[!\[(?<text>$LT)\]\((?<img>[^)\n]+)\)\]\(<?(?<url>[^>)\s\n]+)>?\)}{
            protect(
                osc8($+{img}, image_color('image_link', $+{img}, "!"))
                . osc8($+{url}, mark_color('link', "[") . image_color('image_link', $+{img}, $+{text}) . mark_color('link', "]"))
            )
        }ge;
    }),

    escapes => Step(sub {
        omit_escapes() if omit('escape');
    }),

    # A line which is an image and nothing else is followed by the rows
    # of the image (Text::ANSI::Image, the kitty method).  The rows are
    # protected, so that no other step takes them, and are joined with
    # the line by GS when they are to be kept in one pane (intact=image),
    # as the rows of a table are joined by US.
    image_blocks => Step(sub {
        my @types = grep { $_ ne 'mermaid' } split /:/, $config->{image_types} // '';
        @types or return;
        my $img = image_object(\@types);
        my @added;
        my $dir = image_dir();
        my $width = $config->{fold} ? $config->{fold_width} : 0;
        # A Markdown image, alone or as a link, with the attributes of
        # pandoc (the size in them is for the paper, and is not taken),
        # or an HTML <img> with
        # only <p>, <div>, <a> or <center> around it (README files made
        # from POD have one for the logo).
        s{^(?<line>\h*+
            (?: \[?!\[(?:$LT)?\]\(<?(?<url>[^>)\s\n]+)>?\)(?:$ATTRIBUTES)?(?:\]\([^)\n]*\)(?:$ATTRIBUTES)?)?
              | (?:<(?:p|div|a|center)\b[^>\n]*>\h*)*
                <img\b(?<attr>[^>\n]*)>
                (?:\h*</(?:p|div|a|center)>)*
            )\h*+)\n
        }{
            # the line number, before any other match is made, in the
            # text before protect(), which made a code block one line
            my $at = @App::Greple::md::refill_lines
                ? 1 + (restore(substr($_, 0, $-[0])) =~ tr/\n//) : 0;
            my $above = heading_lines(substr($_, 0, $-[0]));
            my($line, $url, $attr) = @+{qw(line url attr)};
            # a long line of an image is folded in the pane, and takes
            # more lines than the one in the margin
            $above += int((ansi_width($line) - 1) / $width)
                if $width and intact('image') and $config->{image_source};
            # the width and height of an <img> are its size in pixels of
            # CSS, as a browser shows it; a percentage is not taken
            my @size;
            if (defined $attr) {
                ($url) = $attr =~ m{\bsrc\h*=\h*(?|"([^"]*)"|'([^']*)'|([^\s"'>]+))}i;
                @size = map {
                    $attr =~ m{(?<![-\w])$_\h*=\h*(["']?)\h*(\d+(?:\.\d+)?)(?:px)?\h*\1(?=[\s/>]|\z)}i ? $2 : undef
                } qw(width height);
            }
            my $file = defined $url ? local_path($url, $dir) : undef;
            my @rows = $file ? $img->rows($file,
                width => image_width($img, $width),
                rows  => image_rows($img, $above),
                (grep { defined } @size) ? (size => \@size) : (),
            ) : ();
            @rows = align_rows($img, $width, @rows);
            if (@rows) {
                # the line of a shown image is markup only, the Markdown
                # or the HTML tags: it is put as it is in code_info, as the
                # info string of a code fence is, or, with image_source=0,
                # left out, the rows in its place; kept in one pane, the
                # line goes with the rows
                my @line;
                if ($config->{image_source}) {
                    my($indent, $tags) = $line =~ /^(\h*)(.*?)\h*$/;
                    $tags =~ s/\)\K$ATTRIBUTES//g if omit('attribute') and !defined $attr;
                    @line = $indent . protect(md_color('code_info', $tags));
                }
                my($text, $lines) = image_lines(@line, map { protect($_) } @rows);
                push @added, [ $at, $lines - 1 ];
                "$text\n";
            } else {
                "$line\n";
            }
        }mgex;
        $img->flush;
        shift_refill_lines(@added);
    }),

    images => Step(sub {
        s{$SKIP_CODE|!\[(?<text>$LT)\]\(<?(?<url>[^>)\s\n]+)>?\)(?<attr>$ATTRIBUTES)?}{
            my $attr = $+{attr};
            protect(osc8($+{url}, image_color('image', $+{url}, "!") . mark_color('link', "[") . image_color('image', $+{url}, $+{text}) . mark_color('link', "]")))
                . (defined $attr ? attributes($attr) : '')
        }ge;
    }),

    links => Step(sub {
        s{$SKIP_CODE|(?<![!\e])\[(?<text>$LT)\]\(<?(?<url>[^>)\s\n]+)>?\)}{
            protect(osc8($+{url}, mark_color('link', "[") . md_color('link', $+{text}) . mark_color('link', "]")))
        }ge;
    }),

    inline_code => Step(code_inline => sub {
        state $to = $config->{tick_open};
        state $tc = $config->{tick_close};
        s{$CODE}{
            my $content = $+{_content};
            # Strip optional leading/trailing space for multi-backtick (CommonMark)
            $content =~ s/^ (.+) $/$1/ if length($+{_bt}) >= 2;
            protect(md_color('code_tick', $to) . md_color('code_inline', $content) . md_color('code_tick', $tc))
        }ge;
    }),

    headings => Step(header => sub {
        my $hashed = $config->{hashed};
        for my $n (reverse 1..6) {
            next unless active("h$n");
            my $hdr = '#' x $n;
            # up to 3 spaces of indentation; empty headings ("#") too (CommonMark)
            s{^( {0,3}$hdr(?:\h+.*)?)$}{
                my $line = heading_attributes($1);
                $line .= " $hdr"
                    if $hashed->{"h$n"} && $line !~ /\#$/;
                protect(($config->{keep}{"heading-with"} ? $HEADING_MARK : '')
                        . md_color("h$n", restore($line)));
            }mge;
        }
    }),

    horizontal_rules => Step(horizontal_rule => sub {
        s/^([ ]{0,3}(?:[-*_][ ]*){3,})$/protect(md_color('horizontal_rule', $1))/mge;
    }),

    bold_italic => Step(bold => sub {
        s{$SKIP_CODE|(?<!\\)(?<m>\*\*\*)(?<t>.*?)(?<!\\)\g{m}}{
            protect(mark_color('bold', $+{m}) . md_color('bold', md_color('italic', $+{t})) . mark_color('bold', $+{m}))
        }gep;
        s{$SKIP_CODE|$US_OPEN(?<m>___)(?<t>.*?)(?<!\\)\g{m}(?!\w)}{
            protect(mark_color('bold', $+{m}) . md_color('bold', md_color('italic', $+{t})) . mark_color('bold', $+{m}))
        }gep;
    }),

    bold => Step(bold => sub {
        my($open, $close) = flanking('**');
        # no opener inside, so that a closer pairs with the nearest opener
        s{$SKIP_CODE|(?<!\\)(?<m>$open)(?<t>(?:(?!$open).)*?)(?<!\\)$close}{
            mark_color('bold', $+{m}) . md_color('bold', $+{t}) . mark_color('bold', $+{m})
        }gep;
        s{$SKIP_CODE|$US_OPEN(?<m>__)(?<t>.*?)(?<!\\)\g{m}(?!\w)}{
            mark_color('bold', $+{m}) . md_color('bold', $+{t}) . mark_color('bold', $+{m})
        }gep;
    }),

    italic => Step(italic => sub {
        my($open, $close) = flanking('*');
        s{$SKIP_CODE|$US_OPEN(?<m>_)(?<t>(?:(?!_).)+)(?<!\\)\g{m}(?!\w)}{
            mark_color('italic', $+{m}) . md_color('italic', $+{t}) . mark_color('italic', $+{m})
        }gep;
        s{$SKIP_CODE|(?<![\\*])(?<m>$open)(?<t>(?:(?!\*).)+)(?<!\\)$close(?!\*)}{
            mark_color('italic', $+{m}) . md_color('italic', $+{t}) . mark_color('italic', $+{m})
        }gep;
    }),

    strike => Step(strike => sub {
        s{$SKIP_CODE|(?<!\\)(?<m>~~)(?<t>.+?)(?<!\\)\g{m}}{
            mark_color('strike', $+{m}) . md_color('strike', $+{t}) . mark_color('strike', $+{m})
        }gep;
    }),

    # The mark (: or ~, indented by up to two spaces) of each definition
    # of a definition list (pandoc): a term of one line after a blank
    # line, its first definition on the next line or after a blank line,
    # and the lines that go on from there, next to it, indented, or a
    # definition after blank lines.
    # A caption of a table (": caption") is not taken, because the line
    # above it is a row of the table, not a blank line.
    definitions => Step(definition_mark => sub {
        s{
            (?:\A|(?<=\n\n)) (?![ ]{0,2}[:~]\h)\S[^\n]*\n \n?
            [ ]{0,2}[:~]\h [^\n]*(?:\n|\z)
            (?: [^\n]+(?:\n|\z) | \n+(?=\h|[:~]\h) )*
        }{
            ${^MATCH} =~ s/^( {0,2})([:~])(?=\h)/$1 . md_color('definition_mark', $2)/mger
        }xgpe;
    }),

    blockquotes => Step(blockquote => sub {
        s/^( {0,3})((?:>\h?)+)(.*)$/$1 . md_color('blockquote', $2) . $3/mge;
    }),

    # A list item of one line with its description below, indented after
    # an empty line, as an option in a manual, is marked for keep_needs(),
    # and so is a term with its first definition after an empty line
    # (one on the next line is a paragraph with the term to ansicolumn).
    # A code block or a comment, a placeholder here, is not a term.
    items => Step(sub {
        $config->{keep}{"item-with"} or return;
        s{^(?=(\h*)(?:[*+-]|(?:\d+|\#)[.)])\h+\S.*\n(?:\h*\n)+\g{1}\h{2,}\S)}{$ITEM_MARK}mg;
        s{
            (?:\A|(?<=\n\n)) (?![ ]{0,2}(?:\e\[[\d:;]*[mK])*[:~])
            (?=(\S[^\n]*)\n\n[ ]{0,2}(?:\e\[[\d:;]*[mK])*[:~](?:\e\[[\d;]*[mK])*\h)
        }{
            restore($1) =~ /\n/ ? '' : $ITEM_MARK
        }xge;
    }),
);

# The backslashes of the escapes (\*) and of the hard line breaks are
# left out (omit=escape).  An escaped character is protected, so that no
# other step takes it for a mark.  What is not an escape is passed over:
# code spans, the destinations of links, HTML tags, and formulas, which
# are full of backslashes of their own.  Code blocks and comments are
# placeholders by now, and the backslashes of indented code are not
# there (find_blocks).
sub omit_escapes {
    # In a table, \| is a pipe in a code span as well (GFM)
    s{$ROW_MARK\K.*}{
        ${^MATCH} =~ s{\]\([^)\n]*\)(*SKIP)(*FAIL)|\\\|}{ protect($PIPE_MARK) }gre
    }gep;
    # a paragraph does not go on to such a line
    my $break = qr/[ \t>]*(?:$|\#{1,6}(?:\h|$)|(?:[*+-]|\d+[.)])\h|=+\h*$|(?:[-*_]\h*){3,}$|\e\[256m)/m;
    s{
        (?: (?<bt>`++) (?s:(?!\n\h*\r?\n).)+? (?<!`)\g{bt}(?!`)
          | `++
          | \]\( [^)\n]* \)
          | < [A-Za-z/!?] [^<>\n]* >
          | \$\$ (?s:(?!\n\h*\r?\n).)+? \$\$
          | (?<![\$\w]) \$ (?![\s\$]) (?:\\.|[^\\\$\n])+ (?<!\s) \$ (?![\d\$])
        ) (*SKIP)(*FAIL)
        | \\ (?: (?<char>[!-/:-@\[-`\x7b-~]) | (?<eol>(?=\r?\n(?!$break))) )
    }{
        if (defined $+{char}) {
            protect($+{char} eq '|' ? $PIPE_MARK : $+{char});
        } else {
            # a heading is one line, and the backslash at its end a character
            my $start = rindex($_, "\n", $-[0]) + 1;
            substr($_, $start, $-[0] - $start) =~ /^ {0,3}\#{1,6}\h/ ? "\\" : '';
        }
    }xge;
}

#
# Pipeline configuration
#

# Always before headings (protection + links)
my @protect_steps = qw(front_matter code_blocks comments text_tables escapes image_blocks image_links images links);

# Inline steps controlled by heading_markup
my @inline_steps  = qw(inline_code horizontal_rules bold_italic bold italic strike);

# Always last
my @final_steps   = qw(definitions blockquotes items);

sub build_pipeline {
    my $hm = $config->{heading_markup};

    # heading_markup disabled: headings before all inline steps
    if (!$hm) {
        return (@protect_steps, 'headings', @inline_steps, @final_steps);
    }

    # "all" or "1": all inline steps before headings
    my %before;
    if ($hm eq '1' || $hm =~ /^all$/i) {
        %before = map { $_ => 1 } @inline_steps;
    } else {
        # "bold:italic" → collect word tokens, filter to valid inline steps
        my %valid = map { $_ => 1 } @inline_steps;
        %before = map { $_ => 1 } grep { $valid{$_} } ($hm =~ /(\w+)/g);
    }

    my @before_h = grep {  $before{$_} } @inline_steps;
    my @after_h  = grep { !$before{$_} } @inline_steps;

    return (@protect_steps, @before_h, 'headings', @after_h, @final_steps);
}

sub colorize {
    setup_colors();
    @protected = ();

    for my $name (build_pipeline()) {
        my $step = $colorize{$name};
        $step->run if $step->active;
    }

    $_ = restore($_);
    $_;
}

#
# Table formatting
#

# What joins the lines of a part kept intact (config intact) into one
# line, as ansicolumn --intact takes it
my $INTACT_SEP = "\x1F";
# What joins lines kept in one pane, the rows of an image or the lines
# of a row of a table
my $GROUP_SEP = "\x1D";

# Whether the colon separated list of the config KEY has the NAME
sub listed {
    my($key, $name) = @_;
    grep { $_ eq $name } split /:/, $config->{$key} // '';
}

# Whether the part ("table") is kept intact
sub intact { listed(intact => @_) }

# The attributes of pandoc after a heading or an image: {#id .class key="value"}
# and {-}.  In the color of attribute, or left out with omit=attribute.
sub attributes {
    omit('attribute') ? '' : protect(md_color('attribute', $_[0]));
}

# The line of a heading with its attributes in their color
sub heading_attributes {
    $_[0] =~ s/(\h*+)($ATTRIBUTES)(\h*)\z/
        my($space, $end) = ($1, $3);
        my $attr = attributes($2);
        $attr eq '' ? '' : "$space$attr$end"/er;
}

# Whether the part ("comment") is left out of the text (omit)
sub omit { listed(omit => @_) }

# The lines of an image or of a note, joined by newlines, or by GS into
# one line that is kept in one pane (intact=image), and the number of
# lines they take
sub image_lines {
    @_ or return ('', 0);
    intact('image') ? (join($GROUP_SEP, @_), 1) : (join("\n", @_), scalar @_);
}

# Leave out the comments which are lines of their own, and the empty
# line after one that is after an empty line (or at the top), so that
# no two empty lines are left; the lines joined by refill() below them
# go up
sub omit_comments {
    my @removed;
    s{^<!--(?![->])(?s:(?!-->).)*?-->\h*(?:\r?\n|\z)(?<next>\r?\n)?}{
        my($start, $end) = ($-[0], $+[0]);
        # at the top, or after an empty line (the text before it may
        # start with one)
        my $before = $start < 3 ? substr($_, 0, $start) : substr($_, $start - 3, 3);
        my $blank = $start == 0 || $before =~ /(?:\A|\n)\r?\n\z/;
        my $keep = defined $+{next} && !$blank ? $+{next} : '';
        my $gone = restore(substr($_, $start, $end - $start)) =~ tr/\n// - ($keep =~ tr/\n//);
        my $last = restore(substr($_, 0, $end)) =~ tr/\n//;
        push @removed, [ $last, -$gone ] if @App::Greple::md::refill_lines;
        $keep;
    }mge;
    shift_refill_lines(@removed);
}

# The lines of the formatted tables, which are not folded: by the lines
# where format_table() has put them
sub table_regions {
    my %arg = @_;
    delete $arg{&FILELABEL};
    @App::Greple::md::table_shift or return ();
    my @start = (0);
    my $pos = 0;
    while (($pos = index($_, "\n", $pos)) >= 0) {
        push @start, ++$pos;
    }
    push @start, length;
    my($shift, @regions) = (0);
    for my $t (@App::Greple::md::table_shift) {
        my($line, $added, $lines) = @$t;
        my $first = $line + $shift - 1;
        push @regions, [ $start[$first], $start[$first + $lines + $added] // length ];
        $shift += $added;
    }
    @regions;
}

#
# Paragraph refill
#

# The mode of refill by its name: commonmark (1, or --refill with no
# argument) joins the lines but at a hard break, and breaks keeps every
# line break, as the renderers of Qiita and Zenn do
sub refill_mode {
    my $name = shift;
    state $mode = {
        ''         => 'commonmark',
        1          => 'commonmark',
        commonmark => 'commonmark',
        breaks     => 'breaks',
        qiita      => 'breaks',
        zenn       => 'breaks',
        0          => '',
        none       => '',
    };
    $mode->{$name // 0}
        // die "refill: commonmark, breaks, qiita, zenn or none expected: $name\n";
}

# Join the lines of one paragraph (or list item, quote, definition)
# into a single line by ansi_unfold.  A line is left as it is, as
# the start of a new line, when the line before it ends in a hard
# break (two or more spaces, a backslash, or a <br> which is not
# escaped nor in a code span), or when it starts with
# a list marker, or is a horizontal rule, which pandoc may report as
# part of the paragraph (a "#." list, "Text\n***").  The rows of a
# table do not come here: find_blocks() has taken them away.
# From the second line on, up to $depth quote markers and the
# indentation are removed before joining.  A CR before the line
# break (CRLF file) goes with the line break.
sub refill_block {
    my($lines, $depth, $mode) = @_;
    return @$lines if ($mode // '') eq 'breaks';
    my $prefix = qr/^\h*(?:>\h?){0,$depth}\h*/;
    my $marker = qr/^\h*(?:[*+-]|(?:\d+|#)[.)])\h+/;
    my $hr     = qr/^ {0,3}(?:[-*_][ ]*){3,}\r?$/;
    my $def    = qr/^\h*[:~]\h/;
    my $note   = qr/$prefix\[\^[^\]\s]+\]:/;
    my $hard   = qr/(?:(?<!\\)(?:\\\\)*\\|(?<! ) {2,})\r?$/;  # odd number of backslashes, or two spaces (the lookbehinds keep it linear)
    # The definitions of links at the start, which libcmark and pandoc
    # report as lines of the paragraph below them
    my $ref = qr/$prefix\[(?!\^)[^\[\]]+\]:\h*\S+(?:\h+(?:"[^"]*"|'[^']*'|\([^()]*\)))?\h*\r?$/;
    my $refs = 0;
    $refs++ while $refs < @$lines and $lines->[$refs] =~ $ref;
    # which lines end with a <br>; a code span may go over lines
    my @br = map { /(?<!\\)<br\h*\/?>\h*\r?$/i ? 1 : 0 }
        split /\n/, join("\n", @$lines) =~ s{(?<!`)(`++)(?!`)(?s:.+?)(?<!`)\g{1}(?!`)}{${^MATCH} =~ tr/<>/  /r}gper, -1;
    my @out;
    for my $i (keys @$lines) {
        my $line = $lines->[$i];
        if (!@out or $i <= $refs or $out[-1] =~ $hard or $br[$i-1]
            or $line =~ $marker or $line =~ $hr
            or $line =~ $def or $line =~ $note) {
            push @out, $line;
            next;
        }
        $out[-1] .= "\n" . $line =~ s/$prefix//r;
    }
    map { ansi_unfold($_, newline => qr/\r?\n/) } @out;
}

# The line ranges that refill() joined, as [first, last] in the text
# after joining, and the formatted tables, as [first line, lines added,
# lines before formatting],
# both for the current file.  refill_regions() turns them into the
# regions that --fold-by folds.
our @refill_lines;
our @table_shift;

# Front matter at the top of the text: TOML (+++ ... +++) or YAML
# (--- ... --- or ...).  It is not part of CommonMark: pandoc takes TOML
# as a paragraph and YAML as metadata, Markdown::Perl takes YAML as
# metadata, and libcmark takes YAML as paragraphs and list items.  As
# in pandoc, a blank line right after the opening --- makes it a rule.
# Returns the front matter without the line break after its last line,
# or an empty list.  $front_lines is its number of lines, set by
# begin() before the text is changed, for refill and the fold regions.
our $front_lines = 0;
sub front_matter {
    $config->{front_matter} or return;
    $_[0] =~ m{
        \A (?: \+\+\+ \r?\n (?:[^\n]*\n)*? \+\+\+
             | ---    \r?\n (?!\r?\n) (?:[^\n]*\n)*? (?:---|\.\.\.) )
        \h* \r? (?=\n|\z)
    }px ? ${^MATCH} : ();
}

# The region of the front matter, used by --fold-by as --exclude.  The
# text is colored by then, so the region is found by its line count.
sub front_matter_region {
    my %arg = @_;
    delete $arg{&FILELABEL};
    $front_lines or return ();
    my $pos = 0;
    for (1 .. $front_lines) {
        $pos = index($_, "\n", $pos);
        $pos < 0 and return [ 0, length ];
        $pos++;
    }
    [ 0, $pos ];
}

# What the lines are is found once, before anything is changed, by the
# parser of refill: the paragraphs, the tables in them, and indented
# code.  Every step after this goes by what is found here, so that a
# line is not a row of a table to one and text to another.
#
# A table is that of GFM: a line, a delimiter row (---|---) of as many
# cells below it, and the lines with pipes below that, whatever the
# indent, in a list or a quote, with or without the pipes at both ends.  libcmark and Markdown::Perl report it as a paragraph, or the
# end of one.  Two things are not of GFM: a line without a pipe right
# below ends the table, as in pandoc (GFM takes it as a row), and so does
# one starting with a colon and a space, the caption of pandoc; and a
# paragraph may start with the delimiter row, with pipes at both ends,
# when the header is somewhere else (in a container of its own for each
# language, say).  Its rows are marked for format_table(), or left as they
# are written when tables are not formatted (table=0), and are never
# joined.  Other lines with pipes are text.
#
# The backslashes of code by indent, and of a fenced code block indented
# in a list, which are in no paragraph, are kept from omit_escapes().
#
# Returns the blocks, the tables taken away, for refill().
sub find_blocks {
    my $escape = $config->{colorize} && omit('escape');
    my $delim = qr/\|?\h*:?-+:?\h*(?:\|\h*:?-+:?\h*)*+\|?\h*\r?$/;
    my $indented = qr/^(?:\h*>\h?)*(?: {4}| {0,3}\t).*\\/m;
    # a line which can be a delimiter row, with colors or not
    my $table = /^(?=.*\|)(?=.*-)(?:[\h>|:-]|$SGR_SEQ)+\r?$/m && ($config->{table} || $escape);
    my $code  = $escape && /$indented/m;
    # the simple and multiline tables are formatted, a grid table is not
    my(%as_is, @aligned);
    for my $t (grep { pandoc_table($_->{type}) } text_tables($_)) {
        push @aligned, $t if $config->{table} and $t->{type} ne 'grid';
        $as_is{$_} = 1 for $t->{first} .. $t->{last};
    }
    my %tex = $config->{raw_tex} ? raw_tex($_) : ();
    delete @tex{keys %as_is};
    $config->{refill} or $table or $code or %as_is or %tex or return;
    my @blocks = !($config->{refill} or $table or $code) ? ()
        : $config->{refill} || $config->{refill_parser} || parser()
        ? blocks($_, parser => $config->{refill_parser}) : plain_blocks($_);
    my @lines = split /\n/, $_, -1;
    my(@out, %text);
    my $count = 0;
    for my $b (sort { $a->{first} <=> $b->{first} } cut_lines({ %as_is, %tex }, @blocks)) {
        $b->{type} =~ /^(?:Para|Plain|Table)$/ or next;
        my($first, $last) = @{$b}{qw(first last)};
        # libcmark runs a paragraph on past a closing "..." of front matter
        $first = $front_lines + 1 if $first <= $front_lines;
        $last = @lines if $last > @lines;
        $text{$_} = 1 for $first .. $last;
        my $prefix = qr/^\h*(?:>\h?){0,$b->{depth}}\h*/;
        my $list = qr/$prefix(?:(?:[*+-]|\d+[.)]|[:~])\h+)*/;
        # the lines without the prefix, and without colors
        my $bare = sub { $lines[$_[0]-1] =~ s/$_[1]//r =~ s/$SGR_SEQ//gr };
        my($head, $end);
        for my $n ($first .. $last) {
            my $rule = $bare->($n, $prefix);
            $rule =~ /\|/ and $rule =~ /^$delim/ or next;
            my $cells = table_cells($rule);
            if ($n > $first) {
                table_cells($bare->($n - 1, $list)) == $cells or next;
                $head = $n - 1;
            } else {
                $rule =~ /^\|.*\|\h*\r?$/ and $n < $last
                    and table_cells($bare->($n + 1, $prefix)) == $cells or next;
                $head = $n;
            }
            $end = $n;
            $end++ while $end < $last and $bare->($end + 1, $prefix) =~ /^(?!:\h).*(?<!\\)\|/;
            for my $row ($head .. $end) {
                my $line = \$lines[$row-1];
                if (!$config->{table}) {
                    # as written: a pipe without its backslash would
                    # look like one between cells
                    $$line =~ s/\\(?=\|)/$BACKSLASH/g if $escape;
                    next;
                }
                $$line =~ ($row == $head ? $list : $prefix);
                my($pre, $cells) = (substr($$line, 0, $+[0]), substr($$line, $+[0]));
                # the pipes at the ends are outside of the colors
                $cells =~ s/\h*\r?$//;
                $cells =~ s/^((?:$SGR_SEQ)+)\|[ \t]*/|$1/;
                $cells =~ s/[ \t]*(?<!\\)\|((?:$SGR_SEQ)+)$/$1|/;
                $cells = "|$cells"  if $cells !~ /^\|/;
                $cells = "$cells|"  if $cells !~ /.(?<!\\)\|$/;
                $$line = $pre . row_mark($count) . $cells;
            }
            $count++;
            last;
        }
        next if $b->{type} eq 'Table';
        # the lines above the table and below it
        for (defined $head ? ([ $first, $head - 1 ], [ $end + 1, $last ]) : [ $first, $last ]) {
            my($from, $to) = @$_;
            push @out, { %$b, first => $from, last => $to } if $from <= $to;
        }
    }
    $text{$_} = 1 for map { $_->{first} .. $_->{last} } @aligned;
    if ($code) {
        my $fence;
        for my $n ($front_lines + 1 .. @lines) {
            my $line = \$lines[$n-1];
            # a fenced code block which the code_blocks step takes
            if (defined $fence) {
                undef $fence if $$line =~ /^ {0,3}$fence\h*$/;
            } elsif ($$line =~ /^ {0,3}((`|~)\g{2}{2,})/) {
                $fence = qr/\Q$1\E\Q$2\E*/;
            } elsif (!$text{$n} and $$line =~ $indented) {
                $$line =~ s/\\/$BACKSLASH/g;
            }
        }
    }
    $lines[$_-1] = $TEXT_MARK . $lines[$_-1] for keys %as_is;
    $lines[$_-1] = $TEX_MARK  . $lines[$_-1] for keys %tex;
    # from the bottom, as the lines of a table become fewer
    for my $t (reverse @aligned) {
        my($first, $last) = @{$t}{qw(first last)};
        my @rows = map { row_mark($count) . $_ }
            aligned_rows($t->{rule} - $first, map { s/^\Q$TEXT_MARK\E//r } @lines[$first-1 .. $last-1]);
        $count++;
        splice @lines, $first - 1, $last - $first + 1, @rows;
        for my $b (grep { $_->{first} > $last } @out) {
            $_ -= $last - $first + 1 - @rows for @{$b}{qw(first last)};
        }
    }
    $_ = join "\n", @lines;
    @out;
}

# Whether the tables of pandoc of the TYPE are taken (pandoc_table)
sub pandoc_table { grep { listed(pandoc_table => $_) } 'all', 1, @_ }

# The other tables of pandoc, which are text in GFM: simple, multiline and
# grid.  The first two are formatted (aligned_rows), but shown as they are
# written with table=0; a grid table always is, for its cells may have any
# block.  They are found by their lines, with an indent of three spaces at
# most:
#
#   simple     a line of dashes in two groups or more, below a header of
#              one line, to an empty line; without a header, to another
#              such line
#   multiline  the same between two lines of dashes, with empty lines
#              between the rows; without a header, between two lines of
#              groups
#   grid       lines starting with + or |, from one of +---+
#
# A simple table of one column is not told from a heading.  Returns the
# type (simple, multiline or grid), the first and last lines, and the line of groups
# (rule) of each.
sub text_tables {
    my $text = shift;
    $text =~ /^ {0,3}(?:-{2,}\h+-{2,}|\+[-=:]+\+)/m or return ();
    my @lines = plain_lines($text);
    my $dashes = qr/^ {0,3}-{3,}$/;
    my $groups = qr/^ {0,3}-{2,}(?:\h+-{2,})+$/;
    my $border = qr/^ {0,3}\+(?:[-=:]+\+)+$/;
    my(%line, @table);
    my $blank = sub { $_[0] < 0 or $_[0] > $#lines or $lines[$_[0]] eq '' };
    for (my $i = $front_lines; $i < @lines; $i++) {
        my $line = $lines[$i];
        my($first, $last);
        my $type;
        if ($line =~ $border and $blank->($i - 1)) {
            ($first, $last) = ($i, $i);
            $last++ while $last < $#lines and $lines[$last+1] =~ /^ {0,3}[+|]/;
            $last > $first or next;
            $type = 'grid';
        } elsif ($line =~ $groups) {
            my $top = $i;
            $top-- until $blank->($top - 1) or $line{$top};
            # the line which closes it, before an empty one or the caption
            my $close = sub {
                my $re = shift;
                for my $n ($i + 1 .. $#lines) {
                    return $n if $lines[$n] =~ $re
                        and ($blank->($n + 1) or $lines[$n+1] =~ /^(?:[Tt]able)?:/);
                    # not beyond another table or a heading
                    return if $lines[$n] =~ /^ {0,3}(?:#{1,6}\h|<!--|```|~~~)/;
                }
                return;
            };
            if ($top == $i) {
                $first = $i;
                $last = $close->($groups) // $close->($dashes) // next;
            } elsif ($top < $i - 1 and $lines[$top] =~ $dashes) {
                $first = $top;
                $last = $close->($dashes);
            } elsif ($top == $i - 1) {
                $first = $top;
            } else {
                next;
            }
            if (!defined $last) {
                $last = $i;
                $last++ until $blank->($last + 1);
                $last > $i or next;    # no rows
            }
            $type = $lines[$first] =~ $dashes || grep({ $blank->($_) } $first .. $last)
                ? 'multiline' : 'simple';
        } else {
            next;
        }
        push @table, { type => $type, first => $first + 1, last => $last + 1, rule => $i + 1 };
        $line{$_ + 1} = 1 for $first .. $last;
        $i = $last;
    }
    @table;
}

# The rows of a simple or multiline table as those of a pipe table.  $rule is
# the index of the line of groups.  A column goes from its dashes to those of
# the next.  With an empty line in the table, a row is the lines between
# empty lines, and those of a cell are joined as the lines of a paragraph; a
# backslash at the end of one is a line break.  At the end of a cell it leaves
# an empty line, but in the header it is a character.  The alignment comes from the
# header, or the first row without it, as pandoc tells it: a space at its
# left, and room at its right within the dashes.  A text which goes over the
# border of a column is cut there, as in pandoc, for the mistake to be seen.
sub aligned_rows {
    my($rule, @lines) = @_;
    s/\h*\r?$// for @lines;
    my(@start, @len);
    while ($lines[$rule] =~ /-+/g) {
        push @start, $-[0];
        push @len, $+[0] - $-[0];
    }
    my $indent = $start[0];
    $start[0] = 0;
    # Cut at the places where the dashes start.  A wide character half over
    # the border is in the column at the left, and the next column still ends
    # at its own place (pandoc moves all the columns after it by one).
    my $fold = Text::ANSI::Fold->new(
        width => [ (map { $start[$_] - $start[$_-1] } 1 .. $#start), -1 ],
        boundary => 'none', linebreak => 0, tornwide => 'left');
    my $cut = sub { map { $_ // '' } ($fold->text($_[0])->chops)[0 .. $#start] };
    my @head = grep { !/^\h*-+$/ } @lines[0 .. $rule - 1];
    my @body = @lines[$rule + 1 .. $#lines];
    pop @body if @body and $body[-1] =~ /^\h*-+(?:\h+-+)*$/;
    my @row = @head ? [ @head ] : ();
    my $multiline = grep { $_ eq '' } @body;
    if ($multiline) {
        my $new = 1;
        for (@body) {
            if ($_ eq '') { $new = 1; next }
            push @row, [] if $new;
            $new = 0;
            push @{$row[-1]}, $_;
        }
    } else {
        push @row, map { [ $_ ] } @body;
    }
    my $break = (omit('escape') ? '' : '\\') . "\x{2028}";
    my @align;
    my @out = map {
        my $last_break = $multiline && !(@head && $_ == $row[0]);
        my @part = map { [ $cut->($_) ] } @$_;
        my @cell = map {
            my $n = $_;
            my @l = grep { /\S/ } map { $_->[$n] =~ s/\h+$//r } @part;
            $align[$n] //= do {
                my($x) = sort { ansi_width($a) <=> ansi_width($b) }
                    $n ? @l : map { s/^ {0,$indent}//r } @l;
                my $left  = defined $x && $x =~ /^\h/;
                my $right = defined $x && ansi_width($x) < $len[$n];
                $left ? $right ? ':-:' : '-:' : '-';
            };
            my $cell = '';
            for (@l) {
                s/^\h+//;
                s/(?<!\\)\|/$PIPE_MARK/g;
                $cell = $cell eq '' ? $_
                    : $cell =~ s/(?<!\\)((?:\\\\)*)\\$/$1$break/r eq $cell ? ansi_unfold("$cell\n$_")
                    : $cell =~ s/\\$/$break/r . $_;
            }
            # a no-break space, for the break not to be trimmed
            $cell =~ s/(?<!\\)((?:\\\\)*)\\$/$1$break\x{a0}/ if $last_break;
            $cell;
        } keys @start;
        '|' . join('|', map { " $_ " } @cell) . '|';
    } @row;
    splice @out, scalar(@head ? 1 : 0), 0, '|' . join('|', @align) . '|';
    @out;
}

# Raw TeX, as pandoc takes it: at the start of a paragraph, an environment
# to its end, or a command, whose name may be of any letters, to the line
# where its braces are closed, and what follows right below.  Returns a hash
# of the line numbers.
sub raw_tex {
    my $text = shift;
    $text =~ /^ {0,3}\\\pL/m or return ();
    my @lines = plain_lines($text);
    my $name = qr/\\[\pL@]++\*?/;
    my $arg  = qr/(?<arg>\{(?:[^{}\\]++|\\.|(?&arg))*+\})/s;
    my %line;
    for (my $i = $front_lines; $i < @lines; $i++) {
        $lines[$i] =~ /^ {0,3}$name/ or next;
        # below an empty line, a fence of a container, or other TeX
        $i == 0 or $lines[$i-1] =~ /^(?: {0,3}:{3,}.*)?$/ or $line{$i} or next;
        my $last;
        if ($lines[$i] =~ /^ {0,3}\\begin\{([^{}]*)\}/) {
            my($begin, $end) = map { quotemeta "\\$_\{$1\}" } qw(begin end);
            my $depth = 0;
            for my $n ($i .. $#lines) {
                $depth += () = $lines[$n] =~ /$begin/g;
                $depth -= () = $lines[$n] =~ /$end/g;
                $depth <= 0 and $last = $n, last;
            }
        } else {
            my $depth = 0;
            for my $n ($i .. $#lines) {
                # without escaped braces and comments
                my $l = $lines[$n] =~ s/\\[^\pL]//gr =~ s/%.*//r;
                $depth += $l =~ tr/{// - $l =~ tr/}//;
                $depth <= 0 and $last = $n, last;
            }
            # text after the command
            next if defined $last and $last == $i
                and $lines[$i] !~ /^\h*(?:$name|\[[^\]]*\]|$arg|[\h=])+(?:%.*)?$/;
        }
        defined $last or next;
        $line{$_ + 1} = 1 for $i .. $last;
        $i = $last;
    }
    %line;
}

# The lines of the text without spaces at the end; those of fenced code
# blocks and HTML comments are empty, but the first of more than one
sub plain_lines {
    my @lines = split /\n/, shift, -1;
    my($fence, $comment);
    for (@lines) {
        s/\h*\r?$//;
        if ($comment) {
            $comment = 0 if /-->/;
            $_ = '';
        } elsif (defined $fence) {
            undef $fence if /^ {0,3}$fence$/;
            $_ = '';
        } elsif (/^ {0,3}((`|~)\g{2}{2,})/) {
            $fence = qr/\Q$1\E\Q$2\E*/;
        } elsif (/^<!--(?![->])/) {
            $comment = !/-->/;
            s/^<!--.*?-->$//;
        }
    }
    @lines;
}

# Blocks without the given lines
sub cut_lines {
    my($cut, @blocks) = @_;
    %$cut or return @blocks;
    map {
        my $b = $_;
        my @part;
        for my $n ($b->{first} .. $b->{last}) {
            next if $cut->{$n};
            if (@part and $part[-1]{last} == $n - 1) { $part[-1]{last} = $n }
            else { push @part, { %$b, first => $n, last => $n } }
        }
        @part;
    } @blocks;
}

# The number of the cells of a row of a table: an escaped pipe parts none
sub table_cells {
    my $row = shift =~ s/^\h*\|//r =~ s/(?<!\\)\|\h*\r?$//r;
    1 + (() = $row =~ /(?<!\\)\|/g);
}

# Without a parser, the lines between empty ones are taken as paragraphs,
# but those of fenced code blocks and those indented by four or more
sub plain_blocks {
    my @lines = split /\n/, shift, -1;
    my($fence, $first, @blocks);
    for my $n (1 .. @lines + 1) {
        my $line = $lines[$n-1] // '';
        my $text = 0;
        if (defined $fence) {
            undef $fence if $line =~ /^ {0,3}$fence\h*$/;
        } elsif ($line =~ /^ {0,3}((`|~)\g{2}{2,})/) {
            $fence = qr/\Q$1\E\Q$2\E*/;
        } else {
            $text = $line =~ /^ {0,3}[^\s]/;
        }
        if ($text) {
            $first //= $n;
        } elsif (defined $first) {
            push @blocks, { type => 'Para', depth => 0, first => $first, last => $n - 1 };
            undef $first;
        }
    }
    @blocks;
}

# Join the lines of every paragraph (Para) and tight list item or
# definition (Plain) in $_, from the bottom up so that the line numbers
# of the blocks above stay valid, and remember where the joined lines
# are in the result.
sub refill {
    my @blocks = @_;
    @refill_lines = ();
    my @lines = split /\n/, $_, -1;
    my @done;
    my $limit = @lines + 1;
    my $front = $front_lines;
    for my $b (sort { $b->{first} <=> $a->{first} }
               grep { $_->{type} eq 'Para' or $_->{type} eq 'Plain' } @blocks) {
        my($first, $last) = @{$b}{qw(first last)};
        # libcmark runs a paragraph on past a closing "..."
        $first = $front + 1 if $first <= $front;
        next if $last < $first or $last >= $limit;
        $limit = $first;
        my @joined = refill_block([ @lines[$first-1 .. $last-1] ], $b->{depth}, $config->{refill});
        splice @lines, $first-1, $last-$first+1, @joined;
        unshift @done, [ $first, scalar @joined, $last - $first + 1 - @joined ];
    }
    my $shift = 0;
    for my $d (@done) {
        my($first, $count, $removed) = @$d;
        push @refill_lines, [ $first - $shift, $first - $shift + $count - 1 ];
        $shift += $removed;
    }
    $_ = join "\n", @lines;
}

# The lines that refill() joined, one region per line including its
# newline, for --fold-by.  The text has been through colorize(), which
# keeps the number of lines, and format_table(), which does not: the
# tables above a range have added the lines in @table_shift.
sub refill_regions {
    my %arg = @_;
    delete $arg{&FILELABEL};
    return () unless @refill_lines;
    my @start = (0);
    my $pos = 0;
    while (($pos = index($_, "\n", $pos)) >= 0) {
        push @start, ++$pos;
    }
    my $end = length $_;
    my @regions;
    for my $range (@refill_lines) {
        LINE: for my $line ($range->[0] .. $range->[1]) {
            my $shift = 0;
            for my $t (@table_shift) {
                # A line of a table is not folded.  A parser without
                # tables (libcmark) reports a table as a paragraph, and
                # its lines after the first are not lines any more when
                # the table is joined into one (intact=table).
                next LINE if $t->[0] <= $line and $line < $t->[0] + $t->[2];
                $shift += $t->[1] if $t->[0] < $line;
            }
            my $n = $line + $shift;
            last if $n > @start;
            # a line which holds the rows of an image is not folded
            next if substr($_, $start[$n-1], ($start[$n] // $end) - $start[$n-1]) =~ /[\x1D\x{10EEEE}]/;
            push @regions, [ $start[$n-1], $start[$n] // $end ];
        }
    }
    @regions;
}


# What a file must not send to the terminal: everything but colors, and the
# mark of protect(), which would bring back or look for protected text.
my $STRING = qr{
    (?: \e [PX^_] | [\x90\x98\x9e\x9f] )            # DCS, SOS, PM, APC
    (?: [^\x00-\x07\x0e-\x1f\x7f-\x9f]*+ (?: \e\\ | \x9c | \a ) )?
}x;
my $CONTROLS = qr{
    \e \[ (?! 2(?:5[6-9]|6[012])m ) [0-9:;]* m (*SKIP)(*FAIL)
  |
    $osc_re
  |
    $STRING
  |
    $csi_re
  |
    \e [\x20-\x2f]* [\x30-\x7e]
  |
    [\x00-\x08\x0b\x0e-\x1f\x7f-\x9f]
}x;

sub remove_controls {
    s/$CONTROLS//g;
}

# Find the function of a --begin option and load its package, so that a
# module does not have to be given with -M ahead of this one.  A name without
# a package is looked for in main, and then as the function name of the
# module App::Greple::md::name.  Returns the option with the full name.  A
# function that does not exist is only reported, and the text is shown
# without it; a module that exists and does not compile is an error.
sub resolve_function {
    my $spec = shift;
    $spec =~ m{ ^ &? (?<name> \w+ (?: :: \w+ )* ) (?<arg> (?= [(=] | $ ) .* ) }xs or return $spec;
    my($name, $arg) = @+{qw(name arg)};
    my @candidate = $name =~ /::/ ? $name : ("main::$name", "App::Greple::md::${name}::$name");
    no strict q(refs);
    for my $func (@candidate) {
        load_package($func =~ s/::\w+$//r) unless defined &$func;
        return "&$func$arg" if defined &$func;
    }
    warn "--begin: $name: function not found\n";
    return;
}

sub load_package {
    my $package = shift;
    return if $package eq q(main);
    my $file = $package =~ s{::}{/}gr . q(.pm);
    return if eval { require $file; 1 };
    die $@ unless $@ =~ /^Can't locate \Q$file\E /;
}

# The functions of --begin, parsed once.  The names belong to main, as
# with the --begin of greple.
# --begin of greple, given by mdee: the name of the file for the label
# on the border, which ansicolumn reads at the start of the text of each
# file (CONTROL SEQUENCE in its manual), percent-encoded.
sub file_name {
    my %arg = @_;
    my $name = $arg{&FILELABEL} // return;
    utf8::encode($name) if utf8::is_utf8($name);
    $name =~ s/([^-A-Za-z0-9_.\/])/sprintf '%%%02X', ord $1/ge;
    STDOUT->printflush("\e]2674;file=$name\e\\");
}

sub begin_functions {
    state $func = [ map {
        parse_func({ PACKAGE => 'main' }, $_) or die "$_: function format error\n";
        my $spec = resolve_function($_);
        defined $spec ? parse_func({ PACKAGE => 'main' }, $spec) : ();
    } @opt_begin ];
    @$func;
}

sub begin {
    remove_controls();
    $current_file = { @_ }->{&FILELABEL};
    @refill_lines = @table_shift = ();
    for my $func (begin_functions()) {
        $func->call(@_);
    }
    # front matter left out, with the empty lines after it
    if (omit('front_matter') and defined(my $front = front_matter($_))) {
        substr($_, 0, length $front) = '';
        s/\A(?:\r?\n)+//;
    }
    $front_lines = do { my $f = front_matter($_); defined $f ? ($f =~ tr/\n//) + 1 : 0 };
    my @blocks = find_blocks();
    refill(@blocks) if $config->{refill};
    mark_line_breaks() if $config->{table};
    colorize()     if $config->{colorize};
    format_table();
    s/$ESCAPED_PIPE/|/g;
    s/\Q$BACKSLASH\E/\\/g;
    s/\Q$TEXT_MARK\E|\Q$TEX_MARK\E|\Q$ERROR_MARK\E//g;
    keep_needs()   if $config->{keep}{"heading-with"} or $config->{keep}{"item-with"};
}

# A heading is kept with what follows it: the lines it needs in the pane
# are told to ansicolumn by an OSC sequence, as by .ne of roff.  The
# headings have $HEADING_MARK, which is replaced by the sequence here,
# after the images and the tables got their lines.
#
# They are the heading, the empty lines after it, and the first lines
# of the text (keep.heading-with), or all of them when the text is
# shorter.  A line joined by GS is as many as are in it, and the last:
# it is an image, or the head of a table.  The line of an
# HTML tag alone, as <p> around an image, is not counted.  A line may be
# folded by ansicolumn, which takes care of it: the heading goes with
# the first line of a paragraph which is not left at the bottom of a
# pane.  A heading after a heading needs the lines of that, too.
#
# A list item with $ITEM_MARK is kept with its description in the same
# way (keep.item-with).  One which is to be folded is not: the sequence
# at its start would keep --fold-by from folding it, and the number of
# its lines is not known here.
sub keep_needs {
    my %keep = map { $_ => $config->{keep}{$_} } qw(heading-with item-with);
    for (sort keys %keep) {
        $keep{$_} =~ /^[0-9]+$/
            or die "keep.$_: number of lines expected, not '$keep{$_}'\n";
    }
    my @lines = split /\n/, $_, -1;
    my @need;
    for my $i (reverse 0 .. $#lines) {
        # a heading taken as a term has both
        my $item = $lines[$i] =~ s/^\Q$ITEM_MARK//;
        my $type = $lines[$i] =~ s/^\Q$HEADING_MARK// ? 'heading-with'
                 : $item ? 'item-with' : next;
        next if $type eq 'item-with' and $config->{fold}
            and ansi_width($lines[$i]) > $config->{fold_width};
        my $keep = $keep{$type};
        my $next = $i + 1;
        $next++ while $next < @lines and $lines[$next] !~ /\S/;
        my $need = 0;
        if ($next < @lines) {
            my $text = $need[$next] // do {
                my($n, $count) = (0, 0);
                for my $line (@lines[$next .. $#lines]) {
                    last if $count >= $keep or $line !~ /\S/;
                    my $group = $line =~ s/$INTACT_SEP.*//sr =~ tr/\x1D//;
                    $n += 1 + $group;
                    last if $group;
                    $count++ unless $line =~ /^\h*<[^>]*>\h*$/;
                }
                $n;
            };
            $need = $need[$i] = $next - $i + $text;
        }
        $lines[$i] = "\e]2674;need=$need\e\\$lines[$i]" if $need;
    }
    $_ = join "\n", @lines;
}

# A <br> in a table row breaks the cell: a LINE SEPARATOR (U+2028)
# is put after it, which ansicolumn takes as a line break in a cell.
# The <br> stays, as the text is shown as written.  It is done before
# colorize(), while a code span still has its backticks: a <br> in a
# code span, and an escaped one (\<br>), break nothing, nor does one at
# the end of a cell, which would leave an empty line.
sub mark_line_breaks {
    s{$ROW_MARK\K.*}{
        ${^MATCH} =~ s{$CODE(*SKIP)(*FAIL)|(?<!\\)<br\h*/?>\K(?!\h*\|)}{\x{2028}}gir
    }gep;
}

sub format_table {
    # The rows which find_blocks() has marked.  What is before the mark,
    # the indent, the quote markers and the list marker, is put back in
    # front of the lines, and the table has that much less of the width.
    # All the lines go by the header, with spaces for a list marker, as
    # the rows may be indented each in its own way.
    s{^(?:\Q$TEXT_MARK\E.*(?:\n|\z))+|^(?:\Q$TEX_MARK\E.*(?:\n|\z))+|^(?<head>.*?)$ROW_MARK.*\n(?:.*?\e\[258m\g{2}\e\[m.*(?:\n|\z))+}{
        # The line of the table and the number of its lines, taken
        # before any other match is made: one made below would give
        # its own ${^MATCH} and $-[0].
        my $line  = 1 + (substr($_, 0, $-[0]) =~ tr/\n//);
        my($rows, $prefix) = (${^MATCH}, $+{head});
        my $lines = $rows =~ tr/\n//;
        my $table = $rows =~ s/^\Q$TEX_MARK\E//mg ? $rows
            : $rows =~ s/^\Q$TEXT_MARK\E//mg
            # shown as written, and one line too when kept intact
            ? intact('table') ? join_text_table($rows) : $rows
            : format_rows($rows, $prefix);
        push @table_shift, [ $line, ($table =~ tr/\n//) - $lines, $lines ];
        $table;
    }mgep;
}

# The lines of a table shown as written, joined into one (intact=table):
# by GS what is kept in one pane, as in format_rows().  The lines of a row
# are not told, so keep.table=row is as none.
sub join_text_table {
    my @rows = split /\n/, shift;
    my $keep = table_keep();
    my $glue = $keep eq 'all' ? $#rows : 0;
    if ($keep eq 'head') {
        # the line between the header and the first row
        my($rule) = grep { $rows[$_] =~ /^ *(?:-+\h+-|\+[-:]*=)/ } keys @rows;
        $glue = min(($rule // 0) + 1, $#rows);
    }
    $rows[0] . join('', map { ($_ <= $glue ? $GROUP_SEP : $INTACT_SEP) . $rows[$_] } 1 .. $#rows) . "\n";
}

# The lines of a table from its marked rows, $head_prefix being what is
# before the header
sub format_rows {
    my($rows, $head_prefix) = @_;
    # lattice (or pipe) has column separators.  3line and simple have
    # none and a header rule per column: 3line adds a full-width rule
    # above and below, simple the header rule below.  They are formatted
    # as in rule mode and the separators are blanked.
    my $style = $config->{table_style};
    my $open = $style eq '3line' || $style eq 'simple';
    my $sep = ($config->{rule} || $open) ? "\x{2502}" : '|';  # │ or |
    my $prefix = $head_prefix =~ s/$SGR_SEQ(*SKIP)(*FAIL)|[^>\s]/ /gr;
    my $block = $rows =~ s/^.*?$ROW_MARK//mgr =~ s/\n?\z/\n/r;
    # a <br> which breaks a cell (see mark_line_breaks) has the
    # color of br_mark, which the nomark theme makes empty
    $block =~ s{<br\h*/?>(?=\x{2028})}{mark_color('br', ${^MATCH})}giep
        if $config->{colorize};
    my($right, $center) = parse_separator(\$block);
    my(@sep_opt, $gap);
    # An escaped pipe (\|) is not a column separator (GFM).  It is
    # left as written, or marked by omit_escapes().
    if ($config->{table_trim}) {
        # A cell has a space at its left, where the marks are put,
        # and table_gap columns to that place of the next column:
        # the last of them is the column separator (a space in
        # 3line and simple).  With table_gap of 2 or more, the
        # spaces at the right end go when the table does not fit
        # the width with them (ansicolumn 1.70).
        # A no-break space is not trimmed: widen puts one after a
        # character that the terminal draws over two columns, and at
        # the end of a cell it keeps that character off the separator.
        # When it is auto, lattice has a space at the right of every
        # cell if the table fits the width so without wrapping (see
        # below); 3line and simple have two columns between the
        # texts already.
        $gap = $config->{table_gap};
        $gap = $open ? 1 : 0 if $gap eq 'auto';
        @sep_opt = ('-rs', "[^\\S\\x{a0}]*${PIPE}[^\\S\\x{a0}]*", '--table-remove=1,-0', '--padding');
    } else {
        $_++ for @$right, @$center;
        @sep_opt = ('-rs', $PIPE);
    }
    my @align = (
        @$right  ? ('--table-right='  . join(',', @$right))  : (),
        @$center ? ('--table-center=' . join(',', @$center)) : (),
    );
    # Fit table into table_width and/or per-column widths (table_cell).
    # table_cell entries are colon separated because comma separates
    # config parameters; non-trim mode has a phantom first column.
    my(@fit, @width);
    if ($config->{table_width} > 0) {
        my $room = ansi_width($prefix);
        @width = ('-w', max($config->{table_width} - $room, 1));
    }
    if ((my $cell = $config->{table_cell}) ne '') {
        $cell =~ tr/:/,/;
        $cell = "0,$cell" unless $config->{table_trim};
        push @fit, '--cell', $cell;
    }
    if ((my $mark = $config->{table_wrap_mark}) ne '') {
        push @fit, '--table-wrap-mark', $mark;
    }
    if ((my $mark = $config->{table_cell_mark}) ne '') {
        # the header row and the separator row (to ansicolumn a row of
        # "-" cells) are the two header rows and get no mark; a table
        # without a header starts with the separator row
        push @fit, '--table-cell-mark', $mark, '--table-head', $block =~ /\A\|[-:| ]+\n/ ? 1 : 2;
    }
    # How cells are wrapped is given explicitly, so that it does not
    # change with the user's ~/.ansicolumnrc
    my @wrap = map { "--$_=" . $config->{"table_$_"} } qw(runin runout boundary linebreak);
    # kept intact, the lines of a row come joined by GS (see below)
    push @wrap, '--table-group' if intact('table') and table_keep() ne 'none';
    my $format = sub {
        my($gap, @width) = @_;
        my @item = defined $gap ? '--item-format= %s' . ' ' x ($gap - 1) : ();
        call_ansicolumn($block, @sep_opt, @item, '-o', $sep, '-t', '--cu=1', @align, @width, @fit, @wrap);
    };
    my $formatted;
    if (defined $gap && $gap == 0) {   # auto: as wide as it is, first
        $formatted = $format->(2);
        my($first) = $formatted =~ /^([^\n$GROUP_SEP]*)/;
        undef $formatted if @width && ansi_width($first) > $width[1];
        $gap = 1;
    }
    $formatted //= $format->($gap, @width);
    my $table = fix_separator($formatted, $sep);
    if ($open) {
        # blank the column separators and add the rules
        $table =~ tr/\x{2502}\x{253C}\x{251C}\x{2524}/    /;
        if ($style eq '3line') {
            my($first) = $table =~ /^([^\n$GROUP_SEP]*)/;
            my $rule = "\x{2500}" x ansi_width($first);
            $table = "$rule\n$table$rule\n";
        } else {
            my($rule) = $table =~ /^([\x{2500} ]+)$/m;
            $table .= "$rule\n" if defined $rule;
        }
        $table =~ s{^[\x{2500} ]+$}{ ${^MATCH} =~ tr/\x{2500}/-/r }mgep unless $config->{rule};
    }
    # A table is kept intact: its lines joined into one by UNIT
    # SEPARATOR, the last newline kept, for ansicolumn --intact,
    # which lays them out without folding them.  Nothing after this
    # takes a table by its lines but table_regions().
    #
    # What is kept in one pane is joined by GROUP SEPARATOR, which
    # --intact keeps together (keep.table): with "row", the lines of
    # a row, which come from ansicolumn so (--table-group); with
    # "head", also the header, the rule below it and the first
    # row, and a rule below the table (3line, simple) with the last
    # row; with "all", the whole table; with "none", nothing.
    my @rows = split /\n/, $table;
    my @prefix = ($head_prefix, ($prefix) x $#rows);
    if (intact('table')) {
        # the rule below the header: the first rule after a line
        # which is not one (3line has one above the header)
        my $head;
        for my $i (1 .. $#rows) {
            $rows[$i] =~ /^[\x{2500}\x{253C}\x{251C}\x{2524}|\- ]+$/ or next;
            $head = $i;
            last;
        }
        my $keep = table_keep();
        my %glue = map { $_ => 1 }
            $keep eq 'all'    ? 1 .. $#rows
          : $keep eq 'head'   ? 1 .. min(($head // 0) + 1, $#rows)
          : ();
        $glue{$#rows} = 1 if $keep eq 'head' and $open and @rows > 1;
        # a row which is wrapped has lines of its own (--table-group)
        s/$GROUP_SEP\K/$prefix/g for @rows;
        $table = join('', map {
            ($_ == 0 ? '' : $glue{$_} ? $GROUP_SEP : $INTACT_SEP) . $prefix[$_] . $rows[$_]
        } 0 .. $#rows) . "\n";
    } else {
        $table = join '', map { "$prefix[$_]$rows[$_]\n" } 0 .. $#rows;
    }
    $table;
}

# What of a table kept intact is kept in one pane (keep.table): none,
# row, head or all
sub table_keep {
    my $keep = $config->{keep}{table} || 'head';
    $keep =~ /^(?:none|row|head|all)$/
        or die "keep.table: none, row, head or all expected, not '$keep'\n";
    $keep;
}

sub parse_separator {
    my $blockref = shift;
    my $SEP = qr/^\h*+\|(\h*+:?+-++:?+\h*+\|)++\h*+$/mn;
    my ($sep_line) = $$blockref =~ /($SEP)/;
    return ([], []) unless defined $sep_line;
    my @cells = split /\|/, $sep_line, -1;
    shift @cells; pop @cells;
    s/^\h+|\h+$//g for @cells;
    my @right  = grep { $cells[$_-1] =~ /^-+:$/  } 1..@cells;
    my @center = grep { $cells[$_-1] =~ /^:-+:$/ } 1..@cells;
    # Minimize dashes so separator width doesn't inflate column widths
    $$blockref =~ s{$SEP}{ ${^MATCH} =~ s/:?-+:?/-/gr }mpe;
    (\@right, \@center);
}

# Color the code of fenced code blocks by a highlighter of
# Text::ANSI::Highlight: the one of the name in the config highlight,
# or its default for 1.  Takes [ language, code ] of each block, and
# returns as many: the code in colors, or undef for a block which is
# not colored, as one with no language or with one the highlighter
# does not know.  All are undef when the module, the highlighter or
# its command is not there, and the blocks are shown as they are.
#
# All the blocks are given at once, and each is colored by itself.
# What comes back is the code which was given, with colors, so the
# lines are those of the file.
# The labels of the lines of a code block, when it has parts: a block
# of pandoc-embedz has config, template and data.  A line of a part
# labelled NAME is in the color code_NAME, when it is defined.
sub code_labels {
    my($info, $body) = @_;
    my @part = eval {
        require Text::ANSI::Highlight;
        Text::ANSI::Highlight->parts($info, $body);
    } or return ();
    # in a block with labelled parts, the lines of the others, which
    # are between them, have no color
    (grep { defined $_->[2] } @part) or return ();
    map { my @line = split /(?<=\n)/, $_->[1]; ($_->[2] // '') x @line } @part;
}

# the highlighter when none is named: pandoc, in a style for each mode.
# The default style of pandoc, pygments, has yellow, which is hard to
# read on a light background (the values of YAML without quotes), and
# haddock has none.
our $LIGHT_HIGHLIGHT = 'pandoc:haddock';
our $DARK_HIGHLIGHT  = 'pandoc:breezedark';

sub highlight_code {
    my @code = @_;
    my @none = (undef) x @code;
    @code or return @none;
    my $name = $config->{highlight};
    # the default is pandoc, in haddock in the light mode and in a style
    # for a dark screen in the dark mode
    my @with = $name ne '1' ? $name
        : ($config->{mode} // '') eq 'dark' ? $DARK_HIGHLIGHT : $LIGHT_HIGHLIGHT;
    my $hl = eval {
        require Text::ANSI::Highlight;
        # the background is that of the code block: a style for a
        # dark screen has its own
        Text::ANSI::Highlight->new(@with, background => 0);
    } or return @none;
    my @color = eval { $hl->highlight(@code) };
    @color == @code ? @color : @none;
}

sub call_ansicolumn {
    my ($text, @args) = @_;
    require Command::Run;
    require App::ansicolumn;
    Command::Run->new
        ->command(\&App::ansicolumn::ansicolumn, @args)
        ->with(stdin => $text,
               $config->{nofork} ? (nofork => 1, raw => 1) : ())
        ->update
        ->data // '';
}

sub fix_separator {
    my ($text, $sep) = @_;
    my $sep_re = $sep eq "\x{2502}" ? "\x{2502}" : '\\|';
    $text =~ s{^(\h*?)($sep_re)?((?:\h*-+\h*$sep_re)*\h*-+\h*)($sep_re)?(\h*?)$}{
        my($pre, $left, $mid, $right, $post) = ($1, $2, $3, $4, $5);
        if ($sep eq "\x{2502}") {
            ($pre  =~ tr[ ][\x{2500}]r)
            . (defined $left  ? "\x{251C}" : '')
            . ($mid =~ tr[\x{2502} -][\x{253C}\x{2500}\x{2500}]r)
            . (defined $right ? "\x{2524}" : '')
            . ($post =~ tr[ ][\x{2500}]r)
        } else {
            ($pre  =~ tr[ ][-]r)
            . (defined $left  ? '|' : '')
            . ($mid =~ tr[ ][-]r)
            . (defined $right ? '|' : '')
            . ($post =~ tr[ ][-]r)
        }
    }xmeg;
    $text;
}

1;

__DATA__

option default \
    -G --filter --filestyle=once --color=always \
    --begin &__PACKAGE__::begin

define {CODE_BLOCK}  ^ {0,3}(?<bt>(?<fc>[`~])\g{fc}{2,}+)(.*)\n((?s:.*?))^ {0,3}\g{bt}\g{fc}*+\h*$
define {COMMENT}     ^<!--(?![->])(?s:.+?)-->
define {SGR}         (?:\e\[[\d:;]*[mK])*
define {SGR_END}     (?:\e\[[0;]*[mK])*
define {LIST_MARKER} (?:[*+-]|(?:\d+|#)[.)])
define {LIST_ITEM}   ^\h*{LIST_MARKER}\h+.*\n
define {QUOTE_LINE}  ^ {0,3}(?:{SGR}>\h?)+.*\n
# The quote markers with their colors, and the mark of a list item or
# of a definition, colored or not
define {QUOTE_MARKS} (?:{SGR}>[\x20\t]?)*{SGR_END}
define {DEF_MARK}    {SGR}[:~]{SGR_END}
define {ITEM_MARK}   (?:{LIST_MARKER}|{DEF_MARK})
# The prefix of a folded line's continuation lines: the quote markers
# (named group, repeated by ansifold --keepindent=named), then the indent,
# a list marker or the mark of a definition, which become spaces of the
# same width.  Every line matches (all parts may be empty), so that every line
# sets its own prefix.
# After the markers only reset and erase sequences (SGR_END) belong to
# the group: any sequence (SGR) would take the opening of a span that
# follows, and every continuation line would start inside that span.
# Spaces and tabs only, not \h, which takes the full-width space
# (U+3000) too: it starts a paragraph in Japanese and is not an indent.
define {AUTOINDENT}  ^[\x20\t]*(?<q>{QUOTE_MARKS})(?:[\x20\t]*{ITEM_MARK}[\x20\t]+|[\x20\t]+)?
# \h++ does not give the spaces back one by one, each to read the rest
# of the line again, when the last line has no newline
define {DEFINITION}  (?:\A|\G\n|\n\n).+\n\n?( {0,2}{DEF_MARK}\h++.*\n)

option --fold-by \
    -Mtee "&ansifold" --crmode \
        --autoindent='{AUTOINDENT}' \
        --keepindent=named \
        --smart --width=$<shift> --runin=$<shift> --runout=$<shift> --boundary=$<shift> \
    -- \
    --exclude {CODE_BLOCK} \
    --exclude {COMMENT} \
    --exclude &__PACKAGE__::front_matter_region \
    --exclude &__PACKAGE__::table_regions \
    --cm N -E {LIST_ITEM} \
    --cm N -E {DEFINITION} \
    --cm N -E {QUOTE_LINE} \
    --cm N --le &__PACKAGE__::refill_regions \
    --crmode

