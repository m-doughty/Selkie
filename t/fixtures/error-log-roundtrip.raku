use NativeCall;

use Selkie::App::Internal::ErrorLog;
use Selkie::App::Internal::ErrorLogPlatform;

class ErrorLogProbe does Selkie::App::Internal::ErrorLog {
	method install(Str:D $path --> Nil) { self!install-error-log($path) }
	method uninstall(--> Nil) { self!uninstall-error-log }
}

sub posix-write(int32, Str, size_t --> ssize_t)
	is native is symbol("write") { * }
sub windows-write(int32, Str, uint32 --> int32)
	is native("ucrtbase") is symbol("_write") { * }

sub native-stderr(Str:D $message --> Nil) {
	my $written = $*DISTRO.is-win
		?? windows-write(2, $message, $message.encode.bytes)
		!! posix-write(2, $message, $message.encode.bytes);
	die "native stderr write failed" unless $written == $message.encode.bytes;
}

my $scratch = @*ARGS[0].IO;
my $log-a = $scratch.add("nested path").add("first error.log");
my $log-b = $scratch.add("second error.log");
my $blocked = $scratch.add("not-a-file");
$blocked.mkdir;

my $probe = ErrorLogProbe.new;
my $original-windows-handle = IS-WINDOWS
	?? windows-get-std-handle(-12)
	!! Int;

$probe.install($log-a.Str);
if IS-WINDOWS {
	die "Win32 stderr handle was not synchronized with UCRT fd 2"
		unless windows-get-std-handle(-12) == windows-get-osfhandle(2);
}
$*ERR.say("raku-marker-a");
$*ERR.flush;
native-stderr("native-marker-a\n");
$probe.uninstall;
if IS-WINDOWS {
	die "Win32 stderr handle was not restored"
		unless windows-get-std-handle(-12) == $original-windows-handle;
}

$*ERR.say("restored-marker");
$*ERR.flush;

$probe.install("   ");
$*ERR.say("blank-path-marker");
$*ERR.flush;
$probe.uninstall;

$probe.install($blocked.Str);
$*ERR.say("unopenable-path-marker");
$*ERR.flush;
$probe.uninstall;

$probe.install($log-b.Str);
$*ERR.say("raku-marker-b");
$*ERR.flush;
native-stderr("native-marker-b\n");
$probe.uninstall;
$probe.uninstall;

say "child-ok";
