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
my Str $stage = "setup";
CATCH {
	default {
		my $message = "stage=$stage\n{.message}\n{.?backtrace.?full // ''}";
		try $scratch.add("fixture-failure.txt").spurt($message);
		exit 1;
	}
}

my $log-a = $scratch.add("nested path").add("first error.log");
my $log-b = $scratch.add("second error.log");
my $blocked = $scratch.add("not-a-file");
$blocked.mkdir;

my $probe = ErrorLogProbe.new;
my $original-windows-handle = IS-WINDOWS
	?? windows-get-std-handle(WINDOWS-STD-ERROR-HANDLE)
	!! Pointer;

sub same-handle($left, $right --> Bool:D) {
	$left.defined && $right.defined && $left.Int == $right.Int;
}

$stage = "first install";
$probe.install($log-a.Str);
if IS-WINDOWS {
	die "Win32 stderr handle was not synchronized with UCRT fd 2"
		unless same-handle(
			windows-get-std-handle(WINDOWS-STD-ERROR-HANDLE),
			windows-get-osfhandle(2),
		);
}
$stage = "first redirected writes";
$*ERR.say("raku-marker-a");
$*ERR.flush;
native-stderr("native-marker-a\n");
$stage = "first uninstall";
$probe.uninstall;
if IS-WINDOWS {
	die "Win32 stderr handle was not restored"
		unless same-handle(
			windows-get-std-handle(WINDOWS-STD-ERROR-HANDLE),
			$original-windows-handle,
		);
}

$stage = "restored stderr write";
$*ERR.say("restored-marker");
$*ERR.flush;

$stage = "blank-path install";
$probe.install("   ");
$*ERR.say("blank-path-marker");
$*ERR.flush;
$probe.uninstall;

$stage = "unopenable-path install";
$probe.install($blocked.Str);
$*ERR.say("unopenable-path-marker");
$*ERR.flush;
$probe.uninstall;

$stage = "second install";
$probe.install($log-b.Str);
$*ERR.say("raku-marker-b");
$*ERR.flush;
native-stderr("native-marker-b\n");
$stage = "second uninstall";
$probe.uninstall;
$probe.uninstall;

$stage = "complete";
say "child-ok";
