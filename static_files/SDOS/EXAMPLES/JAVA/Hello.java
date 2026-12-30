/* JAVAC /SDOS/EXAMPLES/JAVA/Hello.java -d /TMP
   JAVA -cp /TMP Hello */
public class Hello {
    public static void main(String[] args) {
        System.out.println("Hello World from Java " + System.getProperty("java.version") + "!");
    }
}
