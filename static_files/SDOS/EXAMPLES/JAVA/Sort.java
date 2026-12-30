/* JAVAC /SDOS/EXAMPLES/JAVA/Sort.java -d /TMP
   JAVA -cp /TMP Sort */
import java.util.Arrays;
import java.util.Random;

/** Sorts ten random numbers upwards with its own quicksort and checks the result. */
public class Sort {
    static void sort(int[] a, int low, int high) {
        if (low >= high) return;
        int pivot = a[(low + high) >>> 1], i = low, j = high;
        while (i <= j) {
            while (a[i] < pivot) i++;
            while (a[j] > pivot) j--;
            if (i <= j) { int t = a[i]; a[i++] = a[j]; a[j--] = t; }
        }
        sort(a, low, j);
        sort(a, i, high);
    }

    public static void main(String[] args) {
        int[] numbers = new Random().ints(10, 0, 1000).toArray();
        System.out.println("before: " + Arrays.toString(numbers));
        int[] expected = numbers.clone();
        Arrays.sort(expected);
        sort(numbers, 0, numbers.length - 1);
        System.out.println("after:  " + Arrays.toString(numbers));
        System.out.println(Arrays.equals(numbers, expected) ? "SORT TEST PASS" : "SORT TEST FAILED");
    }
}
