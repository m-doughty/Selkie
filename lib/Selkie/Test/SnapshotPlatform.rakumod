=begin pod

=head1 NAME

Selkie::Test::SnapshotPlatform - platform fd adapter for snapshot testing

=head1 DESCRIPTION

Internal implementation detail used by C<Selkie::Test::Snapshot>.

=end pod

unit module Selkie::Test::SnapshotPlatform;

use NativeCall;

# MoarVM's sync-file implementation stores a CRT `int fd` on Windows and
# uses the Universal CRT in official Rakudo builds.  fopen and the descriptor
# operations must all use that same CRT; msvcrt.dll owns a separate fd table.
our sub snapshot-io-api-spec(Bool:D $is-win --> Map:D) is export(:test) {
	$is-win
		?? Map.new(
			library   => "ucrtbase",
			fopen     => "fopen",
			fileno    => "_fileno",
			dup       => "_dup",
			dup2      => "_dup2",
			null-path => "NUL",
		)
		!! Map.new(
			library   => Str,
			fopen     => "fopen",
			fileno    => "fileno",
			dup       => "dup",
			dup2      => "dup2",
			null-path => "/dev/null",
		)
}

our constant IS-WINDOWS is export = $*DISTRO.is-win;
my constant SNAPSHOT-IO-API = snapshot-io-api-spec(IS-WINDOWS);
our constant NULL-PATH is export = SNAPSHOT-IO-API<null-path>;

our sub snapshot-fopen(Str, Str --> Pointer) is export
	is native(SNAPSHOT-IO-API<library>) is symbol(SNAPSHOT-IO-API<fopen>) { * }
our sub snapshot-fileno(Pointer --> int32) is export
	is native(SNAPSHOT-IO-API<library>) is symbol(SNAPSHOT-IO-API<fileno>) { * }
our sub snapshot-dup(int32 --> int32) is export
	is native(SNAPSHOT-IO-API<library>) is symbol(SNAPSHOT-IO-API<dup>) { * }
our sub snapshot-dup2(int32, int32 --> int32) is export
	is native(SNAPSHOT-IO-API<library>) is symbol(SNAPSHOT-IO-API<dup2>) { * }

# POSIX-only. NativeCall resolves lazily, and Snapshot gates every call on
# IS-WINDOWS before reaching this binding.
our sub snapshot-setsid(--> int32) is export
	is native(Str) is symbol("setsid") { * }
