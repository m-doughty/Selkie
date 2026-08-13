=begin pod

=head1 NAME

Selkie::App::Internal::ErrorLogPlatform - platform fd adapter for error logging

=head1 DESCRIPTION

Internal implementation detail used by C<Selkie::App::Internal::ErrorLog>.

=end pod

unit module Selkie::App::Internal::ErrorLogPlatform;

use NativeCall;

# MoarVM's sync-file implementation stores a CRT `int fd` on Windows and
# calls MSVC's `_open`, `_write`, and `_close` against it.  The official
# Rakudo Windows builds use the Universal CRT, so the matching descriptor
# table lives in ucrtbase.dll.  A descriptor from a Raku IO::Handle must not
# be handed to msvcrt.dll: that is a separate CRT with a separate fd table.
our sub fd-api-spec(Bool:D $is-win --> Map:D) is export(:test) {
	$is-win
		?? Map.new(
			library => "ucrtbase",
			dup     => "_dup",
			dup2    => "_dup2",
			close   => "_close",
		)
		!! Map.new(
			library => Str,
			dup     => "dup",
			dup2    => "dup2",
			close   => "close",
		)
}

our constant IS-WINDOWS is export = $*DISTRO.is-win;
our constant WINDOWS-STD-ERROR-HANDLE is export = 0xFFFF_FFF4;
my constant FD-API = fd-api-spec(IS-WINDOWS);

our sub fd-dup(int32 --> int32) is export
	is native(FD-API<library>) is symbol(FD-API<dup>) { * }
our sub fd-dup2(int32, int32 --> int32) is export
	is native(FD-API<library>) is symbol(FD-API<dup2>) { * }
our sub fd-close(int32 --> int32) is export
	is native(FD-API<library>) is symbol(FD-API<close>) { * }

# Keep the process-wide Win32 standard handle in step with fd 2.  Raku and
# MoarVM write through the UCRT descriptor; native libraries loaded after
# this point commonly initialize stderr from GetStdHandle instead.  Updating
# both covers those two independently-cached views of standard error.
our sub windows-get-osfhandle(int32 --> Pointer) is export
	is native("ucrtbase") is symbol("_get_osfhandle") { * }
# GetStdHandle and SetStdHandle take a DWORD, not a signed integer.  The
# standard-handle constants are C casts such as ((DWORD)-12), whose value at
# the ABI boundary is the unsigned 32-bit integer 0xFFFFFFF4.  Passing -12 as
# an int32 is not portable through foreign-function interfaces.
our sub windows-get-std-handle(uint32 --> Pointer) is export
	is native("kernel32") is symbol("GetStdHandle") { * }
our sub windows-set-std-handle(uint32, Pointer --> int32) is export
	is native("kernel32") is symbol("SetStdHandle") { * }
