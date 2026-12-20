/* Apache-2.0. Android TextUtils.isEmpty leaf adapter for non-Android JS.
 * The original Utils binary remains unchanged. This helper has no HTML logic.
 */
package android.text;
public final class TextUtils {
    public static boolean isEmpty(CharSequence value) {
        return value == null || value.length() == 0;
    }
}
