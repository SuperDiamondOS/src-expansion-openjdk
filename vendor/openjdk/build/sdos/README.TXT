OpenJDK 21 for SDOS

  JAVAC /SDOS/EXAMPLES/JAVA/Hello.java -d .
  JAVA -cp . Hello

JAVA takes the usual options, JAVAC those of the Java compiler. Both start with
settings that suit SDOS (serial garbage collector, at most 256 MB for objects, 192 MB
for JAVAC). Options in the environment variable JAVA_OPTS come after them and win,
for example -Xmx512m.

There: java.base (collections, streams, files, threads, sockets, time ...), the
compiler (java.compiler, jdk.compiler, jdk.zipfs), java.xml, java.logging, java.naming,
java.prefs, java.rmi, java.scripting, java.sql, java.management, jdk.unsupported, and java.desktop for work with
pictures (BufferedImage, ImageIO).
Not there: windows of AWT and Swing, printing, javax.sound, database drivers,
java.net.http, debugging and monitoring (jdb, jcmd, JFR), and loading of native
libraries.

A system built with the expansion lwjgl has windows with OpenGL and OpenAL for games:
see jars/ in this folder and /SDOS/EXAMPLES/JAVA/Cube.java.

This is the HotSpot VM with its compilers: methods that run often become machine
code after a while. JAVA_OPTS=-Xint turns that off.
