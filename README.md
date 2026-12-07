## BusyBox Static

Forked from the original project from Rabindra Dhakal QaidVoid, in [pkgforge-dev](https://github.com/pkgforge-dev/busybox-static) collection.

- The [releases](https://github.com/robang74/busybox-static/releases) section starts with Busybox v1.38.0

### Changes Log

```text
 (c) 2026, Roberto A. Foglietta <roberto.foglietta@gmail.com>, GPLv2

 v1 : multibins in original, and singlebin added later
      two different solutions for two different needs
 v2 : adding cache to fasten the building processes
 v3 : options selection about the building jobrun

 RATIONALE v1

 In origin, this yaml was delivering four artifacts:
 
 1. busybox-aarch64-linux.tar.xz
 2. busybox-x86_64-linux.tar.xz
 3. Source code (zip)
 4. Source code (tar.gz)

 It has modified in a way for which the release creates also the single
 binary build (which is quick when everything is compiled for the single
 binary to compile the herd of binaries), and the new artifacts set is:

 1. busybox-multibins-aarch64-linux.tar.xz
 2. busybox-singlebin-aarch64-linux.tar.xz
 3. busybox-multibins-x86_64-linux.tar.xz
 4. busybox-singlebin-x86_64-linux.tar.xz
 5. busybox-sources-<version>.tar.bz2 (original)

 The multibins archives contain multiple static binaries rather than a single busybox file.
 That was making sense because some systems have no 2MB of RAM to keep loaded with
 a single "massive" binary, but this was about 32bit CPU systems, while 64bit CPU
 modern systems have been developed to work around the 4GB memory limit, precisely.

 RATIONALE v2

 The key element of caching mechanism isn't the docker stuff but this one:

 - touch output/.build-complete

 It seems smart but the real-world use-case is when a new busybox release changes
 a little (micro version, just fixes) and most of the source code remains untouched,
 therefore it doesn't need to be compiled again. However, busybox makefile would check
 the date of last writing of each file and it triggers the compilation anyway. Hence,
 using a file as flag is simple and not dumb, unless introducing a more sophisticated way
 of doing in which writing date is set at a specific date, and a pre-build script checks
 the sha1sum of each file, touching the date of those that have changed, only.
```
