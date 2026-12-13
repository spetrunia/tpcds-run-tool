#!/usr/bin/env perl
#
# extract_json.pl - split JSON documents out of a log file.
#
# Expected entry format (other content between entries is ignored):
#
#   LOG_START       query33.tpl
#   ANALYZE
#   {
#     ... JSON ...
#   }
#
# The JSON document starts with a '{' in the first column and ends with
# the first line that starts with '}' in the first column.
# Each document is written to <name>.json (name taken from LOG_START line,
# with its extension replaced by .json).
#
# A line "LOG_STREAM <stream>" (written by 20-run-queries.sh before each
# query stream) sends the documents that follow to <output_dir>/<stream>/.
#
# Usage: perl extract_json.pl <source_file> [output_dir]
 
use strict;
use warnings;
use File::Basename qw(basename);
use File::Spec;
 
my ($src, $outdir) = @ARGV;
die "Usage: $0 <source_file> [output_dir]\n" unless defined $src;
$outdir = '.' unless defined $outdir;
 
die "Source file '$src' not found\n" unless -f $src;
if (!-d $outdir) {
    mkdir $outdir or die "Cannot create output dir '$outdir': $!\n";
}
 
open(my $in, '<', $src) or die "Cannot open '$src': $!\n";
 
my %used;           # output names already written (to avoid overwriting)
my $name;           # current entry name (from LOG_START)
my $state = 'idle'; # idle -> want_json -> in_json
my @buf;
my $count = 0;
 
my $stream = '';    # current stream (from LOG_STREAM), '' if none

while (my $line = <$in>) {
    # LOG_STREAM starts a new stream: its entries go to <output_dir>/<stream>
    if ($line =~ /^LOG_STREAM\s+(\S+)/) {
        if ($state ne 'idle') {
            warn "Warning: entry '$name' (line $.) had no complete JSON; skipped\n";
        }
        $stream = $1;
        # The name becomes a directory: no '..', '/' or the like
        die "Invalid stream name '$stream' (line $.)\n"
            unless $stream =~ /^[A-Za-z0-9_-]+$/;
        $state  = 'idle';
        @buf    = ();
        next;
    }

    # A new LOG_START always begins a new entry.
    if ($line =~ /^LOG_START\s+(\S+)/) {
        if ($state ne 'idle') {
            warn "Warning: entry '$name' (line $.) had no complete JSON; skipped\n";
        }
        $name  = $1;
        $state = 'want_json';
        @buf   = ();
        next;
    }
 
    if ($state eq 'want_json') {
        # Skip the ANALYZE line and anything else until the opening brace.
        if ($line =~ /^\{/) {
            @buf   = ($line);
            $state = 'in_json';
        }
        next;
    }
 
    if ($state eq 'in_json') {
        push @buf, $line;
        if ($line =~ /^\}/) {
            write_entry($name, \@buf);
            $count++;
            $state = 'idle';
            @buf   = ();
        }
        next;
    }
    # state 'idle': ignore other content
}
 
if ($state ne 'idle') {
    warn "Warning: entry '$name' reached end of file without a closing '}'; skipped\n";
}
 
close($in);
print "Done: wrote $count JSON file(s) to '$outdir'\n";
 
sub write_entry {
    my ($entry_name, $lines) = @_;
 
    # Keep only the file name part (guards against '../' etc.) and
    # replace the extension (.tpl) with .json
    my $base = basename($entry_name);
    $base =~ s/\.[^.]*$//;
    $base = 'unnamed' if $base eq '';
 
    # Entries of a stream go to its own directory
    my $dir = $outdir;
    if ($stream ne '') {
        $dir = File::Spec->catdir($outdir, $stream);
        if (!-d $dir) {
            mkdir $dir or die "Cannot create output dir '$dir': $!\n";
        }
    }

    # If the same name appears more than once, don't overwrite: add _2, _3...
    my $file = "$base.json";
    my $key  = File::Spec->catfile($dir, $file);
    if ($used{$key}++) {
        my $n = $used{$key};
        $file = "${base}_$n.json";
        warn "Warning: duplicate name '$base' in '$dir'; writing to '$file'\n";
    }

    my $path = File::Spec->catfile($dir, $file);
    open(my $out, '>', $path) or die "Cannot write '$path': $!\n";
    print $out @$lines;
    close($out) or die "Error closing '$path': $!\n";
}
