#!/usr/bin/perl

#
# Add ANALYZE FORMAT=JSON after each query.
#
use strict;
use warnings;

die "Usage: $0 <filename>...\n" unless @ARGV;

for my $file (@ARGV) {
    # Read the whole file first, so it's safe to overwrite it afterwards
    open(my $in, '<', $file) or die "Cannot open '$file': $!\n";
    my @lines = <$in>;
    close($in);

    # Converting twice would put ANALYZE twice before each query
    if (grep { /^ANALYZE FORMAT=JSON$/ } @lines) {
        print "$file already has ANALYZE FORMAT=JSON, skipped\n";
        next;
    }

    # Write the modified content back to the same file
    open(my $out, '>', $file) or die "Cannot write '$file': $!\n";
    for my $line (@lines) {
        print $out $line;
        if ($line =~ /\bSTART\b/) {
            print $out "\n" unless $line =~ /\n\z/;   # last line may lack a newline
            print $out "ANALYZE FORMAT=JSON\n";
        }
    }
    close($out);
}

