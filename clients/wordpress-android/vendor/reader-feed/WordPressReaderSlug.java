/* Original WordPress Android ReaderUtils methods, GPL-2.0. */
import java.net.URI;
import org.teavm.jso.JSExport;
public final class WordPressReaderSlug {
 @JSExport public static String wordPressReaderSanitizeSlug(String title){return sanitizeWithDashes(title);}
 public static void main(String[] args){}
public static String sanitizeWithDashes(final String title) {
        if (title == null) {
            return "";
        }

        String trimmedTitle = title.trim();
        if (isValidUrlEncodedString(trimmedTitle)) {
            return trimmedTitle;
        } else {
            return trimmedTitle
                        .replaceAll("&[^\\s]*;", "") // remove html entities
                        .replaceAll("[\\.\\s]+", "-") // replace periods and whitespace with a dash
                        .replaceAll("[^\\p{L}\\p{Nd}\\-]+",
                                "") // remove remaining non-alphanum/non-dash chars (Unicode aware)
                        .replaceAll("--", "-"); // reduce double dashes potentially added above
        }
    }
private static boolean isValidUrlEncodedString(String title) {
        try {
            URI.create(title);
        } catch (IllegalArgumentException e) {
            return false;
        }
        return true;
    }
}
