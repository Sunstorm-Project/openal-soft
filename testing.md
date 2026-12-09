# OpenAL Soft testing

OpenAL Soft 1.25.1 and FreeALUT 1.1.0 built offline with GCC 15.3 for
Solaris 7 SPARC from the recorded source checksums. Solaris accepted
both SVR4 packages and their declared runtime dependencies after the
duplicate external HRTF dataset was removed from the package.

The pthread-linked build passed relocation checks on a Solaris 7
SPARCstation 4 guest. With `ALSOFT_DRIVERS=null` and no `LD_PRELOAD`,
a linked client opened the default playback device, created an OpenAL
context, and generated a 16,356-byte sample through FreeALUT.
This check used the null backend.
